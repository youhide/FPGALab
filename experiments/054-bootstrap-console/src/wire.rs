//! Test-only virtual-clock relay for the production-oriented bootstrap
//! component. Real loopback datagram I/O; no actual key sent down the wire.
use rust_netplay::{Packet, WINDOW};
use session_agreement::{Manifest, WIRE_SESSION};
use session_bootstrap::{generate_nonce, generate_secret, Bootstrap, Status, DEADLINE_MS};
use sha2::{Digest, Sha256};
use std::net::{SocketAddr, UdpSocket};
use std::time::{Duration, Instant};

pub use authenticated_session::AUTH_DATA_LEN as SIZE;
pub struct AuthGate(Bootstrap);
impl AuthGate {
    pub fn seal(&self, p: Packet) -> Option<Vec<u8>> {
        self.0.gate()?.seal(p)
    }
    pub fn unseal(&self, wire: &[u8]) -> Option<Packet> {
        self.0.gate()?.unseal(wire)
    }
}

fn receive(socket: &UdpSocket, expected: SocketAddr) -> Vec<u8> {
    let end = Instant::now() + Duration::from_secs(2);
    let mut buf = [0u8; 256];
    loop {
        match socket.recv_from(&mut buf) {
            Ok((n, source)) => {
                assert_eq!(source, expected);
                return buf[..n].to_vec();
            }
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                assert!(Instant::now() < end, "control receive timeout");
                std::thread::sleep(Duration::from_millis(1));
            }
            Err(e) => panic!("control: {e}"),
        }
    }
}
#[derive(Default)]
struct Link {
    queue: Vec<(u64, usize, Vec<u8>)>,
    sent: u64,
    dropped: u64,
    delivered: u64,
    duplicated: u64,
}
impl Link {
    fn submit(
        &mut self,
        now: u64,
        role: usize,
        wire: Vec<u8>,
        relay: &UdpSocket,
        sockets: &[UdpSocket; 2],
        addresses: [SocketAddr; 2],
    ) {
        self.sent += 1;
        sockets[role]
            .send_to(&wire, relay.local_addr().unwrap())
            .unwrap();
        let wire = receive(relay, addresses[role]);
        if self.sent % 3 == 0 || (role == 0 && now < 300) {
            self.dropped += 1;
            return;
        }
        let due = now + (self.sent % 7) * 10;
        if self.sent % 5 == 0 {
            self.queue.push((due + 30, 1 - role, wire.clone()));
            self.duplicated += 1;
        }
        self.queue.push((due, 1 - role, wire));
    }
}
fn exchange(
    mut peers: [Bootstrap; 2],
    relay: &UdpSocket,
    sockets: &[UdpSocket; 2],
    addresses: [SocketAddr; 2],
) -> ([Bootstrap; 2], Link, u64) {
    let mut link = Link::default();
    for now in (0..DEADLINE_MS).step_by(10) {
        for role in 0..2 {
            for wire in peers[role].tick(now) {
                link.submit(now, role, wire, relay, sockets, addresses);
            }
        }
        link.queue.sort_by_key(|v| std::cmp::Reverse(v.0));
        while link.queue.last().is_some_and(|v| v.0 <= now) {
            let (_, target, wire) = link.queue.pop().unwrap();
            relay.send_to(&wire, addresses[target]).unwrap();
            let received = receive(&sockets[target], relay.local_addr().unwrap());
            link.delivered += 1;
            for reply in peers[target].receive(now, &received) {
                link.submit(now, target, reply, relay, sockets, addresses);
            }
            link.queue.sort_by_key(|v| std::cmp::Reverse(v.0));
        }
        if peers.iter().all(|p| p.status() == Status::Established) {
            assert!(link.dropped > 0 && link.duplicated > 0);
            // Discard scheduled test-relay handshake messages at the fixture
            // transition; the production owner would continue dispatching.
            link.queue.clear();
            return (peers, link, now);
        }
    }
    panic!("handshake did not establish")
}

pub fn establish(
    relay: &UdpSocket,
    sockets: &[UdpSocket; 2],
    addresses: [SocketAddr; 2],
) -> ([AuthGate; 2], [[u8; SIZE]; 2]) {
    for socket in sockets {
        socket.set_nonblocking(true).unwrap();
    }
    // Identify the exact locally compiled simulator artifact, rather than a
    // placeholder. Both instance workers receive this same binary.
    let image = std::env::args().nth(1).expect("compiled RTL");
    let artifact = Sha256::digest(std::fs::read(image).unwrap()).into();
    let manifest = Manifest {
        artifact,
        frames: 24,
        rollback_window: WINDOW,
        initial_state: 0,
    };
    let secret = generate_secret().unwrap();
    let new_peers = || {
        std::array::from_fn(|role| {
            Bootstrap::new(role as u8, generate_nonce().unwrap(), manifest, secret, 0).unwrap()
        })
    };
    let (old, l0, t0) = exchange(new_peers(), relay, sockets, addresses);
    let stale: [[u8; SIZE]; 2] = std::array::from_fn(|role| {
        old[role]
            .gate()
            .unwrap()
            .seal(Packet {
                session: WIRE_SESSION,
                sender: role as u8,
                ack: 0,
                frame: 0,
                value: 3,
            })
            .unwrap()
            .try_into()
            .unwrap()
    });
    let (current, l1, t1) = exchange(new_peers(), relay, sockets, addresses);
    for role in 0..2 {
        assert!(current[1 - role]
            .gate()
            .unwrap()
            .unseal(&stale[role])
            .is_none());
    }
    println!("BOOTSTRAP: epochs {t0}/{t1}ms virtual; {} generated, {} dropped, {} delivered, {} duplicated",l0.sent+l1.sent,l0.dropped+l1.dropped,l0.delivered+l1.delivered,l0.duplicated+l1.duplicated);
    (current.map(AuthGate), stale)
}
