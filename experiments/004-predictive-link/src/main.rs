//! Predictive software and RTL peers. Deterministic *test harness* schedules
//! logical rounds and faults; actual deliveries cross UDP loopback sockets.
use frame_sync::{FrameInput, State, Timeline};
use std::{
    io::{self, BufRead, BufReader, Write},
    net::UdpSocket,
    path::Path,
    process::{Child, ChildStdin, ChildStdout, Command, Stdio},
    time::Duration,
};

const FRAMES: u32 = 360;
const SESSION: u64 = 0x4650_4741_4c41_4234;
fn fail(s: &str) -> io::Error {
    io::Error::other(s)
}
fn buttons(frame: u32, player: u8) -> u8 {
    ((frame / (7 + 3 * u32::from(player)) + u32::from(player) + frame / 37) % 4) as u8
}

trait Replay {
    fn state(&self) -> State;
    fn advance(&mut self, input: [u8; 2]) -> io::Result<()>;
    fn correct(&mut self, frame: u32, player: usize, value: u8) -> io::Result<()>;
}
impl Replay for Timeline {
    fn state(&self) -> State {
        self.state
    }
    fn advance(&mut self, input: [u8; 2]) -> io::Result<()> {
        Timeline::advance(self, input);
        Ok(())
    }
    fn correct(&mut self, frame: u32, player: usize, value: u8) -> io::Result<()> {
        if Timeline::correct(self, frame, player, value) {
            Ok(())
        } else {
            Err(fail("software window exhausted"))
        }
    }
}
struct Rtl {
    child: Child,
    stdin: ChildStdin,
    stdout: BufReader<ChildStdout>,
    state: State,
    max_cycles: u32,
}
impl Rtl {
    fn new(binary: &Path) -> io::Result<Self> {
        let vvp = std::env::var("VVP").unwrap_or_else(|_| "vvp".into());
        let flags = std::env::var("VVP_FLAGS").unwrap_or_default();
        let mut child = Command::new(vvp)
            .args(flags.split_whitespace())
            .arg(binary)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()?;
        let stdin = child
            .stdin
            .take()
            .ok_or_else(|| fail("missing RTL stdin"))?;
        let stdout = BufReader::new(
            child
                .stdout
                .take()
                .ok_or_else(|| fail("missing RTL stdout"))?,
        );
        let mut r = Self {
            child,
            stdin,
            stdout,
            state: State::default(),
            max_cycles: 0,
        };
        r.read_result()?;
        if r.state != State::default() {
            return Err(fail("RTL reset mismatch"));
        }
        Ok(r)
    }
    fn read_result(&mut self) -> io::Result<()> {
        let mut line = String::new();
        if self.stdout.read_line(&mut line)? == 0 {
            return Err(fail("RTL bridge closed"));
        }
        let mut fields = line.split_whitespace();
        let reject = fields.next().ok_or_else(|| fail("missing status"))?;
        let value =
            u128::from_str_radix(fields.next().ok_or_else(|| fail("missing checkpoint"))?, 16)
                .map_err(|_| fail("invalid checkpoint"))?;
        let cycles: u32 = fields
            .next()
            .ok_or_else(|| fail("missing cycle count"))?
            .parse()
            .map_err(|_| fail("invalid cycle count"))?;
        if reject != "0" || fields.next().is_some() {
            return Err(fail("RTL rejected rollback command"));
        }
        self.state = State::from_word(value).ok_or_else(|| fail("noncanonical RTL state"))?;
        self.max_cycles = self.max_cycles.max(cycles);
        Ok(())
    }
    fn command(
        &mut self,
        op: u8,
        input: [u8; 2],
        frame: u32,
        player: usize,
        value: u8,
    ) -> io::Result<()> {
        writeln!(
            self.stdin,
            "{op} {} {} {frame} {player} {value}",
            input[0], input[1]
        )?;
        self.stdin.flush()?;
        self.read_result()
    }
}
impl Replay for Rtl {
    fn state(&self) -> State {
        self.state
    }
    fn advance(&mut self, input: [u8; 2]) -> io::Result<()> {
        self.command(1, input, 0, 0, 0)
    }
    fn correct(&mut self, frame: u32, player: usize, value: u8) -> io::Result<()> {
        self.command(2, [0, 0], frame, player, value)
    }
}
impl Drop for Rtl {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

struct Peer<M: Replay> {
    player: u8,
    machine: M,
    // Full trace buffers are local test instrumentation, not a production history.
    received: Vec<Option<u8>>,
    guessed: Vec<u8>,
    confirmed: u32,
    last_confirmed: u8,
    corrections: usize,
    max_depth: u32,
}
impl<M: Replay> Peer<M> {
    fn new(player: u8, machine: M) -> Self {
        Self {
            player,
            machine,
            received: vec![None; FRAMES as usize],
            guessed: Vec::new(),
            confirmed: 0,
            last_confirmed: 0,
            corrections: 0,
            max_depth: 0,
        }
    }
    fn advance(&mut self) -> io::Result<()> {
        let frame = self.machine.state().frame;
        if frame >= FRAMES || frame - self.confirmed >= 32 {
            return Err(fail("prediction window exhausted"));
        }
        let remote = self.received[frame as usize].unwrap_or(self.last_confirmed);
        let mut inputs = [0; 2];
        inputs[self.player as usize] = buttons(frame, self.player);
        inputs[(1 - self.player) as usize] = remote;
        self.guessed.push(remote);
        self.machine.advance(inputs)
    }
    fn receive(&mut self, p: FrameInput) -> io::Result<()> {
        let current = self.machine.state().frame;
        if p.session != SESSION || p.player != 1 - self.player || p.frame >= current {
            return Err(fail("unexpected packet in test schedule"));
        }
        let i = p.frame as usize;
        if let Some(prev) = self.received[i] {
            return if prev == p.buttons {
                Ok(())
            } else {
                Err(fail("conflicting duplicate"))
            };
        }
        if self.guessed[i] != p.buttons {
            self.machine
                .correct(p.frame, p.player as usize, p.buttons)?;
            self.corrections += 1;
            self.max_depth = self.max_depth.max(current - p.frame);
        }
        self.received[i] = Some(p.buttons);
        while self.confirmed < current {
            let Some(value) = self.received[self.confirmed as usize] else {
                break;
            };
            self.last_confirmed = value;
            self.confirmed += 1;
        }
        Ok(())
    }
}

#[derive(Default, Debug)]
struct Stats {
    scheduled: usize,
    dropped: usize,
    delivered: usize,
    duplicates: usize,
    reordered: usize,
    delayed: usize,
}
struct Link {
    sockets: [UdpSocket; 2],
    pending: Vec<(u32, FrameInput)>,
    stats: Stats,
    highest: [Option<u32>; 2],
    offset: usize,
}
impl Link {
    fn new(offset: usize) -> io::Result<Self> {
        let a = UdpSocket::bind("127.0.0.1:0")?;
        let b = UdpSocket::bind("127.0.0.1:0")?;
        a.connect(b.local_addr()?)?;
        b.connect(a.local_addr()?)?;
        a.set_read_timeout(Some(Duration::from_secs(1)))?;
        b.set_read_timeout(Some(Duration::from_secs(1)))?;
        Ok(Self {
            sockets: [a, b],
            pending: Vec::new(),
            stats: Stats::default(),
            highest: [None; 2],
            offset,
        })
    }
    fn schedule(&mut self, round: u32, p: FrameInput) -> io::Result<()> {
        self.stats.scheduled += 1;
        let sequence = self.stats.scheduled + self.offset;
        if sequence % 5 == 0 {
            self.stats.dropped += 1;
            return Ok(());
        }
        let delay = 1 + (sequence % 7) as u32;
        self.stats.delayed += 1;
        self.pending.push((round + delay, p));
        if sequence % 9 == 0 {
            self.pending.push((round + delay + 2, p));
            self.stats.duplicates += 1;
        }
        if self.pending.len() > 256 {
            return Err(fail("link queue exceeded bound"));
        }
        Ok(())
    }
    fn deliver(&mut self, round: u32) -> io::Result<Vec<FrameInput>> {
        let mut output = Vec::new();
        let mut future = Vec::new();
        for (due, p) in self.pending.drain(..) {
            if due > round {
                future.push((due, p));
                continue;
            }
            let from = p.player as usize;
            let to = 1 - from;
            self.sockets[from].send(&p.encode())?;
            let mut buf = [0; 64];
            let n = self.sockets[to].recv(&mut buf)?;
            let got = FrameInput::decode(&buf[..n]).ok_or_else(|| fail("malformed datagram"))?;
            if got != p {
                return Err(fail("unexpected UDP datagram"));
            }
            if self.highest[from].is_some_and(|f| f > p.frame) {
                self.stats.reordered += 1;
            } else {
                self.highest[from] = Some(p.frame);
            }
            self.stats.delivered += 1;
            output.push(got);
        }
        self.pending = future;
        Ok(output)
    }
    fn transmit_recent(&mut self, round: u32, frame: u32) -> io::Result<()> {
        for p in 0..2u8 {
            // Repeated recent inputs model bounded redundant transmission.
            for f in frame.saturating_sub(6)..frame {
                self.schedule(
                    round,
                    FrameInput {
                        session: SESSION,
                        frame: f,
                        player: p,
                        buttons: buttons(f, p),
                    },
                )?;
            }
        }
        Ok(())
    }
}

fn run(binary: &Path, offset: usize) -> io::Result<()> {
    let mut left = Peer::new(0, Timeline::new(32));
    let mut right = Peer::new(1, Rtl::new(binary)?);
    let mut link = Link::new(offset)?;
    let mut round = 0;
    let mut reference = State::default();
    let mut divergent = 0;
    let mut barriers = 0;
    for frame in 0..FRAMES {
        left.advance()?;
        right.advance()?;
        reference.tick([buttons(frame, 0), buttons(frame, 1)]);
        if left.machine.state() != right.machine.state() {
            divergent += 1;
        }
        link.transmit_recent(round, frame + 1)?;
        for p in link.deliver(round)? {
            if p.player == 0 {
                right.receive(p)?;
            } else {
                left.receive(p)?;
            }
        }
        round += 1;
        if (frame + 1) % 60 == 0 {
            // A laboratory barrier to verify the confirmed timeline and avoid
            // reporting speculative state as final. Not the production pacing model.
            for _ in 0..24 {
                if left.confirmed == frame + 1 && right.confirmed == frame + 1 {
                    break;
                }
                link.transmit_recent(round, frame + 1)?;
                for p in link.deliver(round)? {
                    if p.player == 0 {
                        right.receive(p)?;
                    } else {
                        left.receive(p)?;
                    }
                }
                round += 1;
            }
            if left.confirmed != frame + 1
                || right.confirmed != frame + 1
                || left.machine.state() != reference
                || right.machine.state() != reference
            {
                return Err(fail("confirmed checkpoint mismatch"));
            }
            barriers += 1;
        }
    }
    if divergent == 0
        || left.corrections == 0
        || right.corrections == 0
        || link.stats.dropped == 0
        || link.stats.reordered == 0
    {
        return Err(fail("faults did not exercise rollback"));
    }
    println!("PASS: {FRAMES} predicted frames, {barriers} confirmed barriers, {divergent} speculative disagreements");
    println!(
        "Rust: {} corrections; max depth {}",
        left.corrections, left.max_depth
    );
    println!(
        "RTL: {} corrections; max depth {}; max simulated command edges {}",
        right.corrections, right.max_depth, right.machine.max_cycles
    );
    println!("Link: {:?}", link.stats);
    println!("Final checkpoint = {:032x}", reference.word());
    Ok(())
}
fn main() -> io::Result<()> {
    let binary = std::env::args_os()
        .nth(1)
        .ok_or_else(|| fail("usage: predictive-link <compiled bridge>"))?;
    let offset = std::env::args()
        .nth(2)
        .unwrap_or_else(|| "0".into())
        .parse::<usize>()
        .map_err(|_| fail("invalid fault offset"))?;
    if offset > 1000 {
        return Err(fail("fault offset too large"));
    }
    println!("Fault offset: {offset}");
    run(Path::new(&binary), offset)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn refuses_to_predict_beyond_fixed_window() {
        let mut peer = Peer::new(0, Timeline::new(32));
        for _ in 0..32 {
            peer.advance().unwrap();
        }
        let previous = peer.machine.state();
        assert!(peer.advance().is_err());
        assert_eq!(peer.machine.state(), previous);
        assert_eq!(peer.guessed.len(), 32);
    }

    #[test]
    fn duplicate_is_idempotent_and_conflicting_input_rejected() {
        let mut peer = Peer::new(0, Timeline::new(32));
        peer.advance().unwrap();
        let p = FrameInput {
            session: SESSION,
            frame: 0,
            player: 1,
            buttons: 1,
        };
        peer.receive(p).unwrap();
        let state = peer.machine.state();
        let corrections = peer.corrections;
        peer.receive(p).unwrap();
        assert_eq!(peer.corrections, corrections);
        assert_eq!(peer.machine.state(), state);
        assert!(peer.receive(FrameInput { buttons: 2, ..p }).is_err());
        assert!(peer.receive(FrameInput { frame: 1, ..p }).is_err());
        assert!(peer.receive(FrameInput { session: 0, ..p }).is_err());
        assert!(peer.receive(FrameInput { player: 0, ..p }).is_err());
        assert_eq!(peer.machine.state(), state);
    }
}
