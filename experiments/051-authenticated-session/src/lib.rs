//! Authenticate the existing compatibility gate using HMAC-SHA256 and a
//! pre-established high-entropy session secret. This does not implement
//! secret provisioning, encryption, account identity or anti-cheat.
use hmac::{Hmac, Mac};
use rust_netplay::Packet;
use session_agreement::{Event, Gate, Manifest, Nonce, CONTROL_LEN, DATA_LEN};
use sha2::Sha256;

const TAG: usize = 32;
pub const AUTH_CONTROL_LEN: usize = CONTROL_LEN + TAG;
pub const AUTH_DATA_LEN: usize = DATA_LEN + TAG;
type Mac256 = Hmac<Sha256>;

pub struct AuthGate {
    gate: Gate,
    role: u8,
    key: [u8; 32],
}
#[derive(Debug, PartialEq, Eq)]
pub enum ControlResult {
    Reply(Vec<u8>),
    Opened,
    Duplicate,
    Incompatible,
    Rejected,
    Unauthenticated,
}
impl AuthGate {
    pub fn new(
        role: u8,
        nonce: Nonce,
        manifest: Manifest,
        session_secret: [u8; 32],
    ) -> Option<Self> {
        // Reject obvious missing secret; caller supplies actual CSPRNG entropy.
        if session_secret == [0; 32] {
            return None;
        }
        Some(Self {
            gate: Gate::new(role, nonce, manifest)?,
            role,
            key: session_secret,
        })
    }
    fn mac(&self, domain: &[u8], sender: u8, bytes: &[u8]) -> Mac256 {
        let mut m = Mac256::new_from_slice(&self.key).expect("HMAC accepts a 32-byte key");
        m.update(b"FPGALab/051/v1\0");
        m.update(domain);
        m.update(&[sender]);
        m.update(bytes);
        m
    }
    fn encode(&self, domain: &[u8], bytes: &[u8]) -> Vec<u8> {
        let tag = self.mac(domain, self.role, bytes).finalize().into_bytes();
        let mut out = Vec::with_capacity(bytes.len() + TAG);
        out.extend_from_slice(bytes);
        out.extend_from_slice(&tag);
        out
    }
    fn verify<'b>(&self, domain: &[u8], bytes: &'b [u8], len: usize) -> Option<&'b [u8]> {
        if bytes.len() != len + TAG {
            return None;
        }
        let (payload, tag) = bytes.split_at(len);
        self.mac(domain, 1 - self.role, payload)
            .verify_slice(tag)
            .ok()?;
        Some(payload)
    }
    pub fn hello(&self) -> Vec<u8> {
        self.encode(b"control", &self.gate.hello())
    }
    pub fn is_open(&self) -> bool {
        self.gate.is_open()
    }
    pub fn receive(&mut self, bytes: &[u8]) -> ControlResult {
        let Some(payload) = self.verify(b"control", bytes, CONTROL_LEN) else {
            return ControlResult::Unauthenticated;
        };
        match self.gate.receive(payload) {
            Event::Reply(raw) => ControlResult::Reply(self.encode(b"control", &raw)),
            Event::Opened => ControlResult::Opened,
            Event::Duplicate => ControlResult::Duplicate,
            Event::Incompatible => ControlResult::Incompatible,
            Event::Rejected => ControlResult::Rejected,
        }
    }
    pub fn seal(&self, p: Packet) -> Option<Vec<u8>> {
        Some(self.encode(b"data", &self.gate.seal(p)?))
    }
    pub fn unseal(&self, bytes: &[u8]) -> Option<Packet> {
        self.gate.unseal(self.verify(b"data", bytes, DATA_LEN)?)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use rust_netplay::{PeerWindow, Receipt, WINDOW};
    use session_agreement::WIRE_SESSION;
    fn m() -> Manifest {
        Manifest {
            artifact: [7; 32],
            frames: 96,
            rollback_window: WINDOW,
            initial_state: 12,
        }
    }
    fn gate(role: u8, n: u8, k: u8) -> AuthGate {
        AuthGate::new(role, [n; 16], m(), [k; 32]).unwrap()
    }
    fn pair(a: &mut AuthGate, b: &mut AuthGate) {
        let ControlResult::Reply(x) = b.receive(&a.hello()) else {
            panic!("hello A")
        };
        assert_eq!(a.receive(&x), ControlResult::Opened);
        let ControlResult::Reply(x) = a.receive(&b.hello()) else {
            panic!("hello B")
        };
        assert_eq!(b.receive(&x), ControlResult::Opened);
    }
    fn packet() -> Packet {
        Packet {
            session: WIRE_SESSION,
            sender: 0,
            ack: 0,
            frame: 0,
            value: 2,
        }
    }
    #[test]
    fn opens_only_authenticated_attempt() {
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        let wrong = gate(0, 1, 8);
        assert_eq!(b.receive(&wrong.hello()), ControlResult::Unauthenticated);
        assert!(!b.is_open());
        pair(&mut a, &mut b);
        assert_eq!(b.unseal(&a.seal(packet()).unwrap()), Some(packet()));
    }
    #[test]
    fn all_bit_flips_rejected() {
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        let hello = a.hello();
        for i in 0..hello.len() * 8 {
            let mut bad = hello.clone();
            bad[i / 8] ^= 1 << (i % 8);
            assert_eq!(b.receive(&bad), ControlResult::Unauthenticated);
        }
        pair(&mut a, &mut b);
        let p = a.seal(packet()).unwrap();
        for i in 0..p.len() * 8 {
            let mut bad = p.clone();
            bad[i / 8] ^= 1 << (i % 8);
            assert!(b.unseal(&bad).is_none());
        }
    }
    #[test]
    fn replay_cross_epoch_refused_same_secret() {
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        pair(&mut a, &mut b);
        let stale = a.seal(packet()).unwrap();
        let mut c = gate(0, 3, 7);
        let mut d = gate(1, 4, 7);
        pair(&mut c, &mut d);
        assert!(d.unseal(&stale).is_none());
    }
    #[test]
    fn direction_and_domain_separated() {
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        pair(&mut a, &mut b);
        let p = a.seal(packet()).unwrap();
        assert!(a.unseal(&p).is_none());
        assert_eq!(b.receive(&p), ControlResult::Unauthenticated);
        assert!(b.unseal(&a.hello()).is_none());
    }
    #[test]
    fn authentic_duplicate_does_not_replay_input() {
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        pair(&mut a, &mut b);
        let p = a.seal(packet()).unwrap();
        let mut window = PeerWindow::new(1, WIRE_SESSION, 96);
        assert!(matches!(
            window.receive(b.unseal(&p).unwrap()),
            Receipt::New { .. }
        ));
        assert_eq!(window.receive(b.unseal(&p).unwrap()), Receipt::Duplicate);
    }
    #[test]
    fn stale_control_cannot_open_new_epoch() {
        let a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        let hello = a.hello();
        let ControlResult::Reply(old_ready) = b.receive(&hello) else {
            panic!("old hello");
        };
        let mut fresh = gate(0, 3, 7);
        assert_eq!(fresh.receive(&old_ready), ControlResult::Rejected);
        assert!(!fresh.is_open());
        let mut new_b = gate(1, 4, 7);
        assert!(matches!(new_b.receive(&hello), ControlResult::Reply(_)));
        assert!(!new_b.is_open());
        pair(&mut fresh, &mut new_b);
    }
    #[test]
    fn udp_admission_before_window_mutation() {
        use std::net::UdpSocket;
        use std::time::Duration;
        let tx = UdpSocket::bind("127.0.0.1:0").unwrap();
        let rx = UdpSocket::bind("127.0.0.1:0").unwrap();
        rx.set_read_timeout(Some(Duration::from_secs(2))).unwrap();
        let mut a = gate(0, 1, 7);
        let mut b = gate(1, 2, 7);
        pair(&mut a, &mut b);
        let mut window = PeerWindow::new(1, WIRE_SESSION, 96);
        let mut admitted = 0;
        let mut rejected = 0;
        let mut duplicates = 0;
        let mut buf = [0u8; 512];
        for frame in 0..96 {
            let p = Packet {
                frame,
                ack: frame,
                value: (frame % 4) as u8,
                ..packet()
            };
            let correct = a.seal(p).unwrap();
            let mut altered = correct.clone();
            altered[correct.len() - 1] ^= 1;
            let mut appended = correct.clone();
            appended.push(0);
            for wire in [
                &altered[..],
                &correct[..correct.len() - 1],
                &appended[..],
                &correct[..],
                &correct[..],
            ] {
                tx.send_to(wire, rx.local_addr().unwrap()).unwrap();
                let (n, _) = rx.recv_from(&mut buf).unwrap();
                match b.unseal(&buf[..n]) {
                    None => rejected += 1,
                    Some(packet) => {
                        assert_eq!(packet, p);
                        match window.receive(packet) {
                            Receipt::New { .. } => admitted += 1,
                            Receipt::Duplicate => duplicates += 1,
                            other => panic!("unexpected admission: {other:?}"),
                        }
                    }
                }
            }
            assert_eq!(window.advance(0), Some((p.value, 0, false)));
            window.mark_confirmed(frame);
        }
        assert_eq!(window.confirmed, 96);
        assert_eq!((admitted, rejected, duplicates), (96, 288, 96));
    }
    #[test]
    fn no_empty_key() {
        assert!(AuthGate::new(0, [1; 16], m(), [0; 32]).is_none());
    }
}
