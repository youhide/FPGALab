//! Test-only key/nonce fixtures and a real loopback control exchange.
//! The fault-injecting relay never needs the session key to route inputs.
use authenticated_session::ControlResult;
pub use authenticated_session::{AuthGate, AUTH_DATA_LEN as SIZE};
use rust_netplay::{Packet, WINDOW};
use session_agreement::{Manifest, WIRE_SESSION};
use std::net::{SocketAddr, UdpSocket};
use std::time::{Duration, Instant};

fn gates(nonces: [u8; 2]) -> [AuthGate; 2] {
    let manifest = Manifest {
        artifact: [0x52; 32], // experiment identity fixture, not actual artifact digest
        frames: 24,
        rollback_window: WINDOW,
        initial_state: 0,
    };
    std::array::from_fn(|role| {
        AuthGate::new(role as u8, [nonces[role]; 16], manifest, [0x51; 32]).unwrap()
    })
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
                assert!(Instant::now() < end, "control timeout");
                std::thread::sleep(Duration::from_millis(1));
            }
            Err(e) => panic!("control: {e}"),
        }
    }
}
fn exchange(
    gates: &mut [AuthGate; 2],
    relay: &UdpSocket,
    sockets: &[UdpSocket; 2],
    addresses: [SocketAddr; 2],
) {
    for p in 0..2 {
        let r = relay.local_addr().unwrap();
        let hello = gates[p].hello();
        sockets[p].send_to(&hello, r).unwrap();
        relay
            .send_to(&receive(relay, addresses[p]), addresses[1 - p])
            .unwrap();
        let ControlResult::Reply(ready) = gates[1 - p].receive(&receive(&sockets[1 - p], r)) else {
            panic!("hello rejected");
        };
        sockets[1 - p].send_to(&ready, r).unwrap();
        relay
            .send_to(&receive(relay, addresses[1 - p]), addresses[p])
            .unwrap();
        assert_eq!(
            gates[p].receive(&receive(&sockets[p], r)),
            ControlResult::Opened
        );
    }
    assert!(gates.iter().all(AuthGate::is_open));
}
pub fn establish(
    relay: &UdpSocket,
    sockets: &[UdpSocket; 2],
    addresses: [SocketAddr; 2],
) -> ([AuthGate; 2], [[u8; SIZE]; 2]) {
    for socket in sockets {
        socket.set_nonblocking(true).unwrap();
    }
    let mut old = gates([1, 2]);
    exchange(&mut old, relay, sockets, addresses);
    let stale: [[u8; SIZE]; 2] = std::array::from_fn(|p| {
        old[p]
            .seal(Packet {
                session: WIRE_SESSION,
                sender: p as u8,
                ack: 0,
                frame: 0,
                value: 3,
            })
            .unwrap()
            .try_into()
            .unwrap()
    });
    let mut current = gates([3, 4]);
    exchange(&mut current, relay, sockets, addresses);
    for p in 0..2 {
        assert!(current[1 - p].unseal(&stale[p]).is_none());
    }
    (current, stale)
}
