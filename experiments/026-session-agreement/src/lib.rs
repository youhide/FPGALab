//! Session compatibility and epoch isolation, not authentication.
use rust_netplay::{Packet, SIZE, WINDOW};

pub type Nonce = [u8; 16];
const ZERO: Nonce = [0; 16];
pub const CONTROL_LEN: usize = 4 + 1 + 1 + 16 + 16 + 32 + 4 + 4 + 16;
pub const DATA_LEN: usize = 4 + 32 + SIZE;
pub const WIRE_SESSION: u32 = 26;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Manifest {
    // Caller-supplied identity of the exact core/program/state-format build.
    pub artifact: [u8; 32],
    pub frames: u32,
    pub rollback_window: u32,
    pub initial_state: u128,
}
impl Manifest {
    pub fn valid(self) -> bool {
        self.artifact != [0; 32]
            && self.frames > 0
            && self.frames < u32::MAX - WINDOW
            && self.rollback_window == WINDOW
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Kind {
    Hello = 1,
    Ready = 2,
}
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Control {
    kind: Kind,
    sender: u8,
    nonce: Nonce,
    echo: Nonce,
    manifest: Manifest,
}
impl Control {
    fn encode(self) -> [u8; CONTROL_LEN] {
        let mut b = [0; CONTROL_LEN];
        b[..4].copy_from_slice(b"FC26");
        b[4] = self.kind as u8;
        b[5] = self.sender;
        b[6..22].copy_from_slice(&self.nonce);
        b[22..38].copy_from_slice(&self.echo);
        b[38..70].copy_from_slice(&self.manifest.artifact);
        b[70..74].copy_from_slice(&self.manifest.frames.to_be_bytes());
        b[74..78].copy_from_slice(&self.manifest.rollback_window.to_be_bytes());
        b[78..94].copy_from_slice(&self.manifest.initial_state.to_be_bytes());
        b
    }
    fn decode(b: &[u8]) -> Option<Self> {
        if b.len() != CONTROL_LEN || &b[..4] != b"FC26" || b[5] > 1 {
            return None;
        }
        let kind = match b[4] {
            1 => Kind::Hello,
            2 => Kind::Ready,
            _ => return None,
        };
        let nonce = b[6..22].try_into().ok()?;
        let echo = b[22..38].try_into().ok()?;
        if nonce == ZERO || (kind == Kind::Hello) != (echo == ZERO) {
            return None;
        }
        let manifest = Manifest {
            artifact: b[38..70].try_into().ok()?,
            frames: u32::from_be_bytes(b[70..74].try_into().ok()?),
            rollback_window: u32::from_be_bytes(b[74..78].try_into().ok()?),
            initial_state: u128::from_be_bytes(b[78..94].try_into().ok()?),
        };
        Some(Self {
            kind,
            sender: b[5],
            nonce,
            echo,
            manifest,
        })
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Event {
    Reply([u8; CONTROL_LEN]),
    Opened,
    Duplicate,
    Incompatible,
    Rejected,
}
pub struct Gate {
    role: u8,
    nonce: Nonce,
    manifest: Manifest,
    remote: Option<Nonce>,
}
impl Gate {
    /// The caller must supply a fresh nonzero nonce for every attempt.
    pub fn new(role: u8, nonce: Nonce, manifest: Manifest) -> Option<Self> {
        (role < 2 && nonce != ZERO && manifest.valid()).then_some(Self {
            role,
            nonce,
            manifest,
            remote: None,
        })
    }
    fn control(&self, kind: Kind, echo: Nonce) -> [u8; CONTROL_LEN] {
        Control {
            kind,
            sender: self.role,
            nonce: self.nonce,
            echo,
            manifest: self.manifest,
        }
        .encode()
    }
    pub fn hello(&self) -> [u8; CONTROL_LEN] {
        self.control(Kind::Hello, ZERO)
    }
    pub fn is_open(&self) -> bool {
        self.remote.is_some()
    }
    pub fn receive(&mut self, bytes: &[u8]) -> Event {
        let Some(c) = Control::decode(bytes) else {
            return Event::Rejected;
        };
        if c.sender != 1 - self.role || c.nonce == self.nonce {
            return Event::Rejected;
        }
        if c.manifest != self.manifest {
            return Event::Incompatible;
        }
        if self.remote.is_some_and(|n| n != c.nonce) {
            return Event::Rejected;
        }
        match c.kind {
            // A HELLO alone does not latch a peer nonce. Old HELLOs cannot open a session.
            Kind::Hello => Event::Reply(self.control(Kind::Ready, c.nonce)),
            Kind::Ready if c.echo == self.nonce => {
                if self.remote.is_none() {
                    self.remote = Some(c.nonce);
                    Event::Opened
                } else {
                    Event::Duplicate
                }
            }
            Kind::Ready => Event::Rejected,
        }
    }
    fn pair(&self) -> Option<[u8; 32]> {
        let remote = self.remote?;
        let (zero, one) = if self.role == 0 {
            (self.nonce, remote)
        } else {
            (remote, self.nonce)
        };
        let mut pair = [0; 32];
        pair[..16].copy_from_slice(&zero);
        pair[16..].copy_from_slice(&one);
        Some(pair)
    }
    pub fn seal(&self, packet: Packet) -> Option<[u8; DATA_LEN]> {
        if packet.sender != self.role
            || packet.session != WIRE_SESSION
            || Packet::decode(&packet.encode()) != Some(packet)
        {
            return None;
        }
        let mut b = [0; DATA_LEN];
        b[..4].copy_from_slice(b"FD26");
        b[4..36].copy_from_slice(&self.pair()?);
        b[36..].copy_from_slice(&packet.encode());
        Some(b)
    }
    pub fn unseal(&self, b: &[u8]) -> Option<Packet> {
        if b.len() != DATA_LEN || &b[..4] != b"FD26" || b[4..36] != self.pair()? {
            return None;
        }
        let p = Packet::decode(&b[36..])?;
        (p.sender == 1 - self.role && p.session == WIRE_SESSION).then_some(p)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn manifest() -> Manifest {
        Manifest {
            artifact: [7; 32],
            frames: 96,
            rollback_window: WINDOW,
            initial_state: 12,
        }
    }
    fn gate(role: u8, nonce: u8) -> Gate {
        Gate::new(role, [nonce; 16], manifest()).unwrap()
    }
    fn ready(receiver: &mut Gate, hello: &[u8]) -> [u8; CONTROL_LEN] {
        match receiver.receive(hello) {
            Event::Reply(b) => b,
            other => panic!("unexpected {other:?}"),
        }
    }
    fn pair(a: u8, b: u8) -> (Gate, Gate) {
        let (mut a, mut b) = (gate(0, a), gate(1, b));
        let ba = ready(&mut b, &a.hello());
        let ab = ready(&mut a, &b.hello());
        assert_eq!(a.receive(&ba), Event::Opened);
        assert_eq!(b.receive(&ab), Event::Opened);
        (a, b)
    }
    fn input() -> Packet {
        Packet {
            session: WIRE_SESSION,
            sender: 0,
            ack: 0,
            frame: 0,
            value: 1,
        }
    }
    #[test]
    fn hello_and_unopened_data_do_not_admit() {
        let (mut a, mut b) = (gate(0, 1), gate(1, 2));
        let response = ready(&mut b, &a.hello());
        assert!(!b.is_open());
        assert!(a.seal(input()).is_none());
        assert_eq!(a.receive(&response), Event::Opened);
        assert!(b.unseal(&a.seal(input()).unwrap()).is_none());
        let response = ready(&mut a, &b.hello());
        assert_eq!(b.receive(&response), Event::Opened);
        assert_eq!(b.unseal(&a.seal(input()).unwrap()), Some(input()));
    }
    #[test]
    fn every_manifest_byte_must_match() {
        let mut a = gate(0, 1);
        let b = gate(1, 2);
        let original = b.hello();
        for n in 38..CONTROL_LEN {
            let mut altered = original;
            altered[n] ^= 1;
            assert_eq!(a.receive(&altered), Event::Incompatible);
            assert!(!a.is_open());
        }
        let mut bad = manifest();
        bad.rollback_window += 1;
        assert!(Gate::new(0, [1; 16], bad).is_none());
        assert!(Gate::new(2, [1; 16], manifest()).is_none());
        assert!(Gate::new(0, ZERO, manifest()).is_none());
    }
    #[test]
    fn old_ready_and_payload_cannot_reopen_or_cross_epochs() {
        let (old_a, mut old_b) = pair(1, 2);
        let old_ready = ready(&mut old_b, &old_a.hello());
        let old_data = old_a.seal(input()).unwrap();
        let mut new_a = gate(0, 3);
        assert_eq!(new_a.receive(&old_ready), Event::Rejected);
        assert!(!new_a.is_open());
        let (new_a, mut new_b) = pair(3, 4);
        assert_eq!(new_b.receive(&old_a.hello()), Event::Rejected);
        assert!(new_b.unseal(&old_data).is_none());
        assert_eq!(new_b.unseal(&new_a.seal(input()).unwrap()), Some(input()));
        let repeat = new_a.control(Kind::Ready, [4; 16]);
        assert_eq!(new_b.receive(&repeat), Event::Duplicate);
    }
    #[test]
    fn malformed_sizes_roles_and_bindings_rejected() {
        let (mut a, b) = pair(1, 2);
        let control = b.hello();
        for len in 0..CONTROL_LEN {
            assert_eq!(a.receive(&control[..len]), Event::Rejected);
        }
        let data = a.seal(input()).unwrap();
        for len in 0..DATA_LEN {
            assert!(b.unseal(&data[..len]).is_none());
        }
        for n in 0..36 {
            let mut altered = data;
            altered[n] ^= 1;
            assert!(b.unseal(&altered).is_none());
        }
        assert!(a.unseal(&data).is_none());
        let mut wrong = input();
        wrong.sender = 1;
        assert!(a.seal(wrong).is_none());
        assert_eq!(a.receive(&a.hello()), Event::Rejected);
    }
}
