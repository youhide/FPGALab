//! Linux session bootstrap with bounded retries and explicit readiness.
//! A secret is generated locally and must be provisioned out of band.
use authenticated_session::{AuthGate, ControlResult, AUTH_CONTROL_LEN, AUTH_DATA_LEN};
use rust_netplay::{Packet, NO_INPUT};
use session_agreement::{Manifest, Nonce, WIRE_SESSION};
use std::io;

pub const RETRY_MS: u64 = 100;
pub const DEADLINE_MS: u64 = 5_000;

fn random_nonzero<const N: usize>() -> io::Result<[u8; N]> {
    let mut bytes = [0; N];
    // Linux OS CSPRNG; no PRNG or predictable seed fallback.
    getrandom::fill(&mut bytes).map_err(|error| io::Error::other(error.to_string()))?;
    if bytes == [0; N] {
        return Err(io::Error::other("random value unavailable"));
    }
    Ok(bytes)
}
pub fn generate_secret() -> io::Result<[u8; 32]> {
    random_nonzero()
}
pub fn generate_nonce() -> io::Result<Nonce> {
    random_nonzero()
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Status {
    Opening,
    Established,
    Expired,
}

pub struct Bootstrap {
    gate: AuthGate,
    role: u8,
    start: u64,
    last: u64,
    next_retry: u64,
    status: Status,
}
impl Bootstrap {
    pub fn new(
        role: u8,
        nonce: Nonce,
        manifest: Manifest,
        secret: [u8; 32],
        start: u64,
    ) -> Option<Self> {
        Some(Self {
            gate: AuthGate::new(role, nonce, manifest, secret)?,
            role,
            start,
            last: start,
            next_retry: start,
            status: Status::Opening,
        })
    }
    pub fn status(&self) -> Status {
        self.status
    }
    /// Monotonic time in milliseconds, supplied by the owning network loop.
    fn clock(&mut self, now: u64) -> bool {
        if now < self.last
            || (self.status == Status::Opening && now.saturating_sub(self.start) >= DEADLINE_MS)
        {
            self.status = Status::Expired;
        }
        self.last = now;
        self.status != Status::Expired
    }
    fn proof(&self) -> Option<Vec<u8>> {
        self.gate.seal(Packet {
            session: WIRE_SESSION,
            sender: self.role,
            ack: 0,
            frame: NO_INPUT,
            value: 0,
        })
    }
    /// Tick emits at most one HELLO and one current-epoch proof per interval.
    pub fn tick(&mut self, now: u64) -> Vec<Vec<u8>> {
        if !self.clock(now) || self.status != Status::Opening || now < self.next_retry {
            return vec![];
        }
        self.next_retry = now.saturating_add(RETRY_MS);
        let mut result = vec![self.gate.hello()];
        if let Some(proof) = self.proof() {
            result.push(proof);
        }
        result
    }
    /// Keep answering authenticated HELLO after local establishment; a peer
    /// whose last READY or proof was lost can still complete. Non-control
    /// proof packets never generate replies, preventing response loops.
    pub fn receive(&mut self, now: u64, wire: &[u8]) -> Vec<Vec<u8>> {
        if !self.clock(now) {
            return vec![];
        }
        if wire.len() == AUTH_CONTROL_LEN {
            match self.gate.receive(wire) {
                ControlResult::Reply(ready) => {
                    let mut r = vec![ready];
                    if let Some(proof) = self.proof() {
                        r.push(proof);
                    }
                    r
                }
                ControlResult::Opened => self.proof().into_iter().collect(),
                _ => vec![],
            }
        } else if wire.len() == AUTH_DATA_LEN {
            if let Some(p) = self.gate.unseal(wire) {
                if p.frame == NO_INPUT && p.ack == 0 && p.value == 0 {
                    self.status = Status::Established;
                }
            }
            vec![]
        } else {
            vec![]
        }
    }
    /// Caller may pass gameplay only after peer readiness is proven. The
    /// owner must continue routing handshake messages back to Bootstrap.
    pub fn gate(&self) -> Option<&AuthGate> {
        (self.status == Status::Established).then_some(&self.gate)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use rust_netplay::WINDOW;
    use std::{collections::HashSet, net::UdpSocket, time::Duration};

    fn manifest() -> Manifest {
        Manifest {
            artifact: [0x53; 32],
            frames: 24,
            rollback_window: WINDOW,
            initial_state: 0,
        }
    }
    fn pair() -> [Bootstrap; 2] {
        let secret = generate_secret().unwrap();
        std::array::from_fn(|role| {
            Bootstrap::new(role as u8, generate_nonce().unwrap(), manifest(), secret, 0).unwrap()
        })
    }
    #[test]
    fn random_material_is_not_constant() {
        let mut keys = HashSet::new();
        let mut nonces = HashSet::new();
        for _ in 0..64 {
            assert!(keys.insert(generate_secret().unwrap()));
            assert!(nonces.insert(generate_nonce().unwrap()));
        }
    }
    #[test]
    fn bounded_deadline_with_wrong_key() {
        let mut a = Bootstrap::new(0, [1; 16], manifest(), [7; 32], 0).unwrap();
        let mut b = Bootstrap::new(1, [2; 16], manifest(), [8; 32], 0).unwrap();
        let mut sent = 0;
        for now in (0..=DEADLINE_MS).step_by(10) {
            for wire in a.tick(now) {
                sent += 1;
                assert!(b.receive(now, &wire).is_empty());
            }
            for wire in b.tick(now) {
                sent += 1;
                assert!(a.receive(now, &wire).is_empty());
            }
            assert!(a.gate().is_none() && b.gate().is_none());
        }
        assert_eq!(sent, 100);
        assert_eq!(a.status(), Status::Expired);
        assert_eq!(b.status(), Status::Expired);
    }
    #[test]
    fn backward_clock_is_terminal() {
        let mut a = pair().into_iter().next().unwrap();
        assert_eq!(a.tick(20).len(), 1);
        assert!(a.tick(19).is_empty());
        assert_eq!(a.status(), Status::Expired);
        assert!(a.tick(200).is_empty());
    }
    #[test]
    fn established_side_answers_peer_after_lost_final_proof() {
        let [mut a, mut b] = pair();
        let hello_a = a.tick(0).remove(0);
        let ready_b = b.receive(0, &hello_a).remove(0);
        assert_eq!(a.receive(0, &ready_b).len(), 1); // drop A proof
        let hello_b = b.tick(0).remove(0);
        let ready_and_proof_a = a.receive(0, &hello_b);
        assert_eq!(ready_and_proof_a.len(), 2);
        let proof_b = b.receive(0, &ready_and_proof_a[0]).remove(0);
        // Drop A proof again; B's proof establishes A only.
        a.receive(0, &proof_b);
        assert_eq!(a.status(), Status::Established);
        assert_eq!(b.status(), Status::Opening);
        let retry = b.tick(RETRY_MS);
        assert_eq!(retry.len(), 2);
        let reply = a.receive(RETRY_MS, &retry[0]);
        assert_eq!(reply.len(), 2);
        b.receive(RETRY_MS, &reply[1]);
        assert_eq!(b.status(), Status::Established);
        assert!(a.tick(RETRY_MS).is_empty());
    }
    #[test]
    fn loss_reordering_and_asymmetric_ready() {
        let mut a = pair();
        let sockets: [UdpSocket; 2] = std::array::from_fn(|_| {
            let s = UdpSocket::bind("127.0.0.1:0").unwrap();
            s.set_read_timeout(Some(Duration::from_secs(1))).unwrap();
            s
        });
        let mut queue: Vec<(u64, usize, Vec<u8>)> = vec![];
        let mut sent = 0;
        let mut dropped = 0;
        let mut delivered = 0;
        let mut done = None;
        for now in (0..DEADLINE_MS).step_by(10) {
            for role in 0..2 {
                for wire in a[role].tick(now) {
                    sent += 1;
                    if sent % 3 == 0 || (role == 0 && now < 300) {
                        dropped += 1;
                    } else {
                        queue.push((now + (sent % 5) * 10, 1 - role, wire));
                    }
                }
            }
            queue.sort_by_key(|v| std::cmp::Reverse(v.0));
            while queue.last().is_some_and(|v| v.0 <= now) {
                let (_, target, wire) = queue.pop().unwrap();
                sockets[1 - target]
                    .send_to(&wire, sockets[target].local_addr().unwrap())
                    .unwrap();
                let mut buf = [0; 256];
                let (n, _) = sockets[target].recv_from(&mut buf).unwrap();
                delivered += 1;
                for reply in a[target].receive(now, &buf[..n]) {
                    sent += 1;
                    if sent % 3 == 0 {
                        dropped += 1;
                    } else {
                        queue.push((now + 10 + (sent % 5) * 10, 1 - target, reply));
                    }
                }
                queue.sort_by_key(|v| std::cmp::Reverse(v.0));
            }
            if a.iter().all(|p| p.status() == Status::Established) {
                done = Some(now);
                break;
            }
        }
        assert!(done.is_some() && dropped > 0 && delivered > 0);
        let p = Packet {
            session: WIRE_SESSION,
            sender: 0,
            ack: 0,
            frame: 0,
            value: 1,
        };
        assert_eq!(
            a[1].gate()
                .unwrap()
                .unseal(&a[0].gate().unwrap().seal(p).unwrap()),
            Some(p)
        );
        println!("BOOTSTRAP: established at {}ms virtual time, {sent} generated, {dropped} dropped, {delivered} delivered",done.unwrap());
    }
}
