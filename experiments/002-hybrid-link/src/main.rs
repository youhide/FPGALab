//! A Linux-only hybrid lockstep experiment, with a live RTL subprocess.
//! Loopback sockets and a deliberately impaired relay; not an Internet service.
use frame_sync::State;
use std::{
    io::{self, BufRead, BufReader, Write},
    net::{SocketAddr, UdpSocket},
    path::Path,
    process::{Child, ChildStdin, ChildStdout, Command, Stdio},
    sync::{
        atomic::{AtomicBool, Ordering},
        Arc,
    },
    thread,
    time::{Duration, Instant},
};

const FRAMES: u32 = 240;
const SESSION: u64 = 0x4650_4741_4c41_4232;
const RETRY: Duration = Duration::from_millis(4);
const DEADLINE: Duration = Duration::from_secs(3);
fn fail(s: &str) -> io::Error {
    io::Error::other(s)
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Packet {
    frame: u32,
    player: u8,
    input: u8,
    prev_input: u8,
    before: u128,
    prev_before: u128,
}
impl Packet {
    const LEN: usize = 51;
    fn encode(self) -> [u8; Self::LEN] {
        let mut b = [0; Self::LEN];
        b[..4].copy_from_slice(b"FL02");
        b[4..12].copy_from_slice(&SESSION.to_le_bytes());
        b[12..16].copy_from_slice(&self.frame.to_le_bytes());
        b[16] = self.player;
        b[17] = self.input;
        b[18] = self.prev_input;
        b[19..35].copy_from_slice(&self.before.to_le_bytes());
        b[35..51].copy_from_slice(&self.prev_before.to_le_bytes());
        b
    }
    fn decode(b: &[u8]) -> Option<Self> {
        if b.len() != Self::LEN
            || &b[..4] != b"FL02"
            || u64::from_le_bytes(b[4..12].try_into().ok()?) != SESSION
            || b[16] > 1
            || b[17] > 3
            || b[18] > 3
        {
            return None;
        }
        let frame = u32::from_le_bytes(b[12..16].try_into().ok()?);
        let before = u128::from_le_bytes(b[19..35].try_into().ok()?);
        let prev_before = u128::from_le_bytes(b[35..51].try_into().ok()?);
        if frame > FRAMES
            || State::from_word(before)?.frame != frame
            || State::from_word(prev_before)?.frame != frame.saturating_sub(1)
        {
            return None;
        }
        Some(Self {
            frame,
            player: b[16],
            input: b[17],
            prev_input: b[18],
            before,
            prev_before,
        })
    }
}

trait Machine {
    fn state(&self) -> State;
    fn advance(&mut self, input: [u8; 2]) -> io::Result<State>;
}
struct Software(State);
impl Machine for Software {
    fn state(&self) -> State {
        self.0
    }
    fn advance(&mut self, input: [u8; 2]) -> io::Result<State> {
        self.0.tick(input);
        Ok(self.0)
    }
}

struct Rtl {
    child: Child,
    stdin: ChildStdin,
    stdout: BufReader<ChildStdout>,
    state: State,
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
        let mut rtl = Self {
            child,
            stdin,
            stdout,
            state: State::default(),
        };
        if rtl.command(0, [0, 0], 0)? != State::default() {
            return Err(fail("RTL reset disagrees with reference"));
        }
        Ok(rtl)
    }
    fn command(&mut self, op: u8, input: [u8; 2], word: u128) -> io::Result<State> {
        writeln!(self.stdin, "{op} {} {} {word:032x}", input[0], input[1])?;
        self.stdin.flush()?;
        let mut line = String::new();
        if self.stdout.read_line(&mut line)? == 0 {
            return Err(fail("RTL bridge closed"));
        }
        let word =
            u128::from_str_radix(line.trim(), 16).map_err(|_| fail("invalid RTL checkpoint"))?;
        self.state = State::from_word(word).ok_or_else(|| fail("noncanonical RTL state"))?;
        Ok(self.state)
    }
}
impl Machine for Rtl {
    fn state(&self) -> State {
        self.state
    }
    fn advance(&mut self, input: [u8; 2]) -> io::Result<State> {
        self.command(1, input, 0)
    }
}
impl Drop for Rtl {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

fn buttons(frame: u32, player: u8) -> u8 {
    ((frame / (11 + 3 * u32::from(player)) + u32::from(player)) % 4) as u8
}

fn peer(
    socket: UdpSocket,
    player: u8,
    mut machine: impl Machine,
    done: Arc<[AtomicBool; 2]>,
) -> io::Result<Vec<u128>> {
    socket.set_read_timeout(Some(RETRY))?;
    let mut checkpoints = vec![machine.state().word()];
    let mut previous = machine.state();
    let mut prev_input = 0;
    let mut buf = [0; 128];
    for frame in 0..FRAMES {
        let local_input = buttons(frame, player);
        let before = machine.state();
        let p = Packet {
            frame,
            player,
            input: local_input,
            prev_input,
            before: before.word(),
            prev_before: previous.word(),
        };
        let payload = p.encode();
        let deadline = Instant::now() + DEADLINE;
        let mut retry_at = Instant::now();
        loop {
            if Instant::now() >= deadline {
                return Err(fail("peer stalled"));
            }
            if Instant::now() >= retry_at {
                socket.send(&payload)?;
                retry_at = Instant::now() + RETRY;
            }
            let n = match socket.recv(&mut buf) {
                Ok(n) => n,
                Err(e)
                    if matches!(
                        e.kind(),
                        io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                    ) =>
                {
                    continue
                }
                Err(e) => return Err(e),
            };
            let Some(remote) = Packet::decode(&buf[..n]).filter(|p| p.player == 1 - player) else {
                continue;
            };
            let (input, remote_before, remote_after) = if remote.frame == frame {
                (remote.input, remote.before, None)
            } else if remote.frame == frame + 1 {
                (remote.prev_input, remote.prev_before, Some(remote.before))
            } else {
                continue;
            };
            if remote_before != before.word() {
                return Err(fail("checkpoint mismatch before tick"));
            }
            let mut inputs = [0; 2];
            inputs[player as usize] = local_input;
            inputs[(1 - player) as usize] = input;
            let state = machine.advance(inputs)?;
            if remote_after.is_some_and(|s| s != state.word()) {
                return Err(fail("checkpoint mismatch after tick"));
            }
            checkpoints.push(state.word());
            previous = before;
            prev_input = local_input;
            break;
        }
    }
    // Advertise the final checkpoint until both local test peers have reached it.
    // The shared completion flag belongs only to the laboratory harness.
    done[player as usize].store(true, Ordering::Release);
    let deadline = Instant::now() + DEADLINE;
    let final_packet = Packet {
        frame: FRAMES,
        player,
        input: 0,
        prev_input,
        before: machine.state().word(),
        prev_before: previous.word(),
    }
    .encode();
    while !done[(1 - player) as usize].load(Ordering::Acquire) {
        if Instant::now() >= deadline {
            return Err(fail("other peer failed to finish"));
        }
        socket.send(&final_packet)?;
        thread::sleep(RETRY);
    }
    Ok(checkpoints)
}

#[derive(Default, Debug)]
struct Stats {
    seen: usize,
    dropped: usize,
    delayed: usize,
    duplicated: usize,
    forwarded: usize,
    reordered: usize,
}
fn forward_packet(
    socket: &UdpSocket,
    dest: SocketAddr,
    bytes: &[u8],
    stats: &mut Stats,
    highest: &mut [Option<u32>; 2],
) -> io::Result<()> {
    socket.send_to(bytes, dest)?;
    stats.forwarded += 1;
    if let Some(packet) = Packet::decode(bytes) {
        let slot = &mut highest[packet.player as usize];
        if slot.is_some_and(|frame| frame > packet.frame) {
            stats.reordered += 1;
        } else {
            *slot = Some(packet.frame);
        }
    }
    Ok(())
}

fn relay(
    socket: UdpSocket,
    a: SocketAddr,
    b: SocketAddr,
    stop: Arc<AtomicBool>,
) -> io::Result<Stats> {
    use std::collections::VecDeque;
    socket.set_read_timeout(Some(Duration::from_millis(1)))?;
    let mut stats = Stats::default();
    let mut highest = [None; 2];
    let mut pending = VecDeque::<(Instant, SocketAddr, Vec<u8>)>::new();
    let mut buf = [0; 128];
    while !stop.load(Ordering::Acquire) {
        let now = Instant::now();
        let count = pending.len();
        for _ in 0..count {
            let item = pending.pop_front().unwrap();
            if item.0 <= now {
                forward_packet(&socket, item.1, &item.2, &mut stats, &mut highest)?;
            } else {
                pending.push_back(item);
            }
        }
        let (n, source) = match socket.recv_from(&mut buf) {
            Ok(v) => v,
            Err(e)
                if matches!(
                    e.kind(),
                    io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                ) =>
            {
                continue
            }
            Err(e) => return Err(e),
        };
        let dest = if source == a {
            b
        } else if source == b {
            a
        } else {
            continue;
        };
        stats.seen += 1;
        if stats.seen % 7 == 0 {
            stats.dropped += 1;
            continue;
        }
        if stats.seen % 5 == 0 {
            stats.delayed += 1;
            if pending.len() >= 64 {
                return Err(fail("relay queue exceeded bound"));
            }
            pending.push_back((
                Instant::now() + Duration::from_millis(9),
                dest,
                buf[..n].to_vec(),
            ));
        } else {
            forward_packet(&socket, dest, &buf[..n], &mut stats, &mut highest)?;
        }
        if stats.seen % 11 == 0 {
            forward_packet(&socket, dest, &buf[..n], &mut stats, &mut highest)?;
            stats.duplicated += 1;
        }
    }
    Ok(stats)
}

fn run(binary: &Path) -> io::Result<()> {
    let rtl = Rtl::new(binary)?;
    let a = UdpSocket::bind("127.0.0.1:0")?;
    let b = UdpSocket::bind("127.0.0.1:0")?;
    let relay_socket = UdpSocket::bind("127.0.0.1:0")?;
    let (a_addr, b_addr) = (a.local_addr()?, b.local_addr()?);
    a.connect(relay_socket.local_addr()?)?;
    b.connect(relay_socket.local_addr()?)?;
    let stop = Arc::new(AtomicBool::new(false));
    let done = Arc::new([AtomicBool::new(false), AtomicBool::new(false)]);
    let relay_stop = stop.clone();
    let relay = thread::spawn(move || relay(relay_socket, a_addr, b_addr, relay_stop));
    let a_done = done.clone();
    let left = thread::spawn(move || peer(a, 0, Software(State::default()), a_done));
    let right = thread::spawn(move || peer(b, 1, rtl, done));
    let left = left.join();
    let right = right.join();
    stop.store(true, Ordering::Release);
    let stats = relay.join().map_err(|_| fail("relay panic"))??;
    let left = left.map_err(|_| fail("software peer panic"))??;
    let right = right.map_err(|_| fail("RTL peer panic"))??;
    let mut reference = State::default();
    let mut expected = vec![reference.word()];
    for frame in 0..FRAMES {
        reference.tick([buttons(frame, 0), buttons(frame, 1)]);
        expected.push(reference.word());
    }
    if left != right || left != expected {
        return Err(fail("trace divergence"));
    }
    if stats.dropped == 0 || stats.delayed == 0 || stats.duplicated == 0 || stats.reordered == 0 {
        return Err(fail("impairment not exercised"));
    }
    println!(
        "PASS: {FRAMES} frames, {} exact checkpoints (Rust, simulated RTL, reference)",
        expected.len()
    );
    println!("Relay: {stats:?}");
    println!("Final checkpoint = {:032x}", reference.word());
    Ok(())
}

fn main() -> io::Result<()> {
    let binary = std::env::args_os()
        .nth(1)
        .ok_or_else(|| fail("usage: hybrid-link <compiled bridge>"))?;
    run(Path::new(&binary))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn packets_reject_invalid_version_player_session_frame_and_checkpoint() {
        let p = Packet {
            frame: 0,
            player: 0,
            input: 1,
            prev_input: 0,
            before: State::default().word(),
            prev_before: State::default().word(),
        };
        let bytes = p.encode();
        assert_eq!(Packet::decode(&bytes), Some(p));
        for (index, value) in [(0, 0), (4, 0), (12, 1), (16, 2), (17, 4), (34, 128)] {
            let mut bad = bytes;
            bad[index] = value;
            assert!(Packet::decode(&bad).is_none(), "field {index}");
        }
        assert!(Packet::decode(&bytes[..50]).is_none());
    }
}
