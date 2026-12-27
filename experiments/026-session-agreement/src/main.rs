use frame_sync::{State, Timeline};
use rust_netplay::{Packet, PeerWindow, Receipt, WINDOW};
use session_agreement::{Event, Gate, Manifest, CONTROL_LEN, DATA_LEN, WIRE_SESSION};
use std::collections::VecDeque;
use std::net::UdpSocket;
use std::time::Duration;

const FRAMES: u32 = 96;
fn input(role: usize, f: u32) -> u8 {
    ((f.wrapping_mul(17 + role as u32 * 6) ^ (f >> 1) ^ (role as u32 * 13)) & 3) as u8
}
struct Host {
    gate: Gate,
    window: PeerWindow,
    timeline: Timeline,
    opened: Option<u32>,
    corrections: u32,
    predictions: u32,
    peak: u32,
    stale: u32,
    incompatible: u32,
}
impl Host {
    fn new(role: u8, nonce: u8, manifest: Manifest) -> Self {
        Self {
            gate: Gate::new(role, [nonce; 16], manifest).unwrap(),
            window: PeerWindow::new(role, WIRE_SESSION, manifest.frames),
            timeline: Timeline::new(WINDOW as usize),
            opened: None,
            corrections: 0,
            predictions: 0,
            peak: 0,
            stale: 0,
            incompatible: 0,
        }
    }
    fn handle(&mut self, role: usize, bytes: &[u8], round: u32) -> Option<Vec<u8>> {
        if bytes.len() == CONTROL_LEN {
            match self.gate.receive(bytes) {
                Event::Reply(b) => Some(b.to_vec()),
                Event::Opened => {
                    assert_eq!(self.window.head, 0);
                    assert!(self.opened.replace(round).is_none());
                    None
                }
                Event::Incompatible => {
                    self.incompatible += 1;
                    None
                }
                Event::Rejected => {
                    self.stale += 1;
                    None
                }
                Event::Duplicate => None,
            }
        } else if let Some(packet) = self.gate.unseal(bytes) {
            match self.window.receive(packet) {
                Receipt::New {
                    correction: Some((f, value)),
                } => {
                    assert!(self.timeline.correct(f, 1 - role, value));
                    self.corrections += 1;
                }
                Receipt::Conflict | Receipt::Invalid => panic!("admitted invalid input"),
                _ => {}
            }
            while let Some(f) = self.window.next_confirmable() {
                self.window.mark_confirmed(f);
            }
            None
        } else {
            self.stale += 1;
            None
        }
    }
    fn step(&mut self, role: usize) {
        if !self.gate.is_open() {
            assert_eq!(self.window.head, 0);
            return;
        }
        if let Some((a, b, pred)) = self.window.advance(input(role, self.window.head)) {
            self.timeline.advance([a, b]);
            self.predictions += u32::from(pred);
            self.peak = self.peak.max(self.window.head - self.window.confirmed);
            while let Some(f) = self.window.next_confirmable() {
                self.window.mark_confirmed(f)
            }
        }
    }
}
fn manifest() -> Manifest {
    // Fixed public fixture identity, not a dynamically measured binary hash.
    Manifest {
        artifact: [0x26; 32],
        frames: FRAMES,
        rollback_window: WINDOW,
        initial_state: State::default().word(),
    }
}
fn old_datagrams() -> [[u8; DATA_LEN]; 2] {
    let mut a = Gate::new(0, [1; 16], manifest()).unwrap();
    let mut b = Gate::new(1, [2; 16], manifest()).unwrap();
    let Event::Reply(ba) = b.receive(&a.hello()) else {
        panic!()
    };
    let Event::Reply(ab) = a.receive(&b.hello()) else {
        panic!()
    };
    assert_eq!(a.receive(&ba), Event::Opened);
    assert_eq!(b.receive(&ab), Event::Opened);
    let packet = |sender| Packet {
        session: WIRE_SESSION,
        sender,
        ack: 0,
        frame: 0,
        value: 3,
    };
    [a.seal(packet(0)).unwrap(), b.seal(packet(1)).unwrap()]
}
fn sockets() -> [UdpSocket; 2] {
    let a = UdpSocket::bind("127.0.0.1:0").unwrap();
    let b = UdpSocket::bind("127.0.0.1:0").unwrap();
    a.connect(b.local_addr().unwrap()).unwrap();
    b.connect(a.local_addr().unwrap()).unwrap();
    for s in [&a, &b] {
        s.set_read_timeout(Some(Duration::from_secs(1))).unwrap();
    }
    [a, b]
}
#[derive(Default)]
struct Relay {
    schedule: VecDeque<(u32, usize, Vec<u8>)>,
    serial: u32,
    dropped: u32,
    duplicated: u32,
    delivered: u32,
    seed: u32,
}
impl Relay {
    fn submit(&mut self, round: u32, sender: usize, bytes: Vec<u8>) {
        self.serial += 1;
        let n = self
            .serial
            .wrapping_mul(0x9e3779b9)
            .rotate_left(self.seed % 31)
            ^ self.seed;
        if n % 7 == 0 {
            self.dropped += 1;
            return;
        }
        let delay = n % 5;
        self.schedule
            .push_back((round + delay, sender, bytes.clone()));
        if n % 9 == 0 {
            self.duplicated += 1;
            self.schedule.push_back((round + delay + 1, sender, bytes));
        }
    }
    fn deliver(&mut self, round: u32, sockets: &[UdpSocket; 2], hosts: &mut [Host; 2]) {
        // Reverse the due subset to force a different arrival order.
        let mut due = Vec::new();
        let mut future = VecDeque::new();
        while let Some(item) = self.schedule.pop_front() {
            if item.0 <= round {
                due.push(item)
            } else {
                future.push_back(item)
            }
        }
        self.schedule = future;
        for (_, sender, bytes) in due.into_iter().rev() {
            assert_eq!(sockets[sender].send(&bytes).unwrap(), bytes.len());
            let mut buf = [0; 256];
            let receiver = 1 - sender;
            let len = sockets[receiver].recv(&mut buf).unwrap();
            assert_eq!(&buf[..len], &bytes);
            self.delivered += 1;
            if let Some(response) = hosts[receiver].handle(receiver, &buf[..len], round) {
                self.submit(round + 1, receiver, response)
            }
        }
    }
}
fn simulate(seed: u32, mismatch: bool) {
    let sockets = sockets();
    let m = manifest();
    let mut m1 = m;
    if mismatch {
        m1.artifact[0] ^= 1;
    }
    let mut hosts = [Host::new(0, 3, m), Host::new(1, 4, m1)];
    let old = old_datagrams();
    let mut relay = Relay {
        seed,
        ..Default::default()
    };
    let mut rounds = 0;
    for round in 0..4000 {
        rounds = round + 1;
        for role in 0..2 {
            // Inject old-session data both before and after opening.
            if round % 11 == 0 {
                relay.submit(round, role, old[role].to_vec());
            }
            // HELLOs continue after local admission, so a lost READY cannot strand the other peer.
            if round % 3 == 0 {
                relay.submit(round, role, hosts[role].gate.hello().to_vec());
            }
            if role == 0 || round % 2 == 0 {
                hosts[role].step(role);
            }
            if hosts[role].gate.is_open() {
                for p in hosts[role].window.packets() {
                    relay.submit(round, role, hosts[role].gate.seal(p).unwrap().to_vec());
                }
            }
        }
        relay.deliver(round, &sockets, &mut hosts);
        if mismatch && round == 100 {
            break;
        }
        if !mismatch && hosts.iter().all(|h| h.window.finished()) {
            break;
        }
        assert!(relay.schedule.len() <= 100);
    }
    if mismatch {
        assert!(hosts
            .iter()
            .all(|h| !h.gate.is_open() && h.window.head == 0 && h.incompatible > 0));
        println!(
            "mismatch seed={seed} rounds={rounds} admitted=0 advanced=0 incompatible={} stale={}",
            hosts.iter().map(|h| h.incompatible).sum::<u32>(),
            hosts.iter().map(|h| h.stale).sum::<u32>()
        );
    } else {
        let mut oracle = State::default();
        for f in 0..FRAMES {
            oracle.tick([input(0, f), input(1, f)]);
        }
        for h in &hosts {
            assert!(h.window.finished());
            assert_eq!(h.timeline.state, oracle);
            assert!(h.peak <= WINDOW);
            assert!(h.stale > 0);
        }
        assert!(hosts.iter().map(|h| h.corrections).sum::<u32>() > 0);
        println!("compatible seed={seed} rounds={rounds} open={:?}/{:?} completed={}/{} dropped={} duplicate={} delivered={} stale={} predictions={} corrections={} peak={}/{} checkpoint={:032x}",hosts[0].opened,hosts[1].opened,hosts[0].window.head,hosts[1].window.head,relay.dropped,relay.duplicated,relay.delivered,hosts.iter().map(|h|h.stale).sum::<u32>(),hosts.iter().map(|h|h.predictions).sum::<u32>(),hosts.iter().map(|h|h.corrections).sum::<u32>(),hosts[0].peak,hosts[1].peak,oracle.word());
    }
}
fn main() {
    for seed in [11, 29, 71] {
        simulate(seed, false);
    }
    simulate(17, true);
}
