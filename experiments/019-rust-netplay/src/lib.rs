//! Bounded input-only peer window. Logical frame numbers are monotonic within
//! a short session; the wire format reserves u32::MAX and does not wrap frames.
use std::collections::BTreeMap;

pub const WINDOW: u32 = 4;
pub const NO_INPUT: u32 = u32::MAX;
pub const SIZE: usize = 18;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Packet {
    pub session: u32,
    pub sender: u8,
    pub ack: u32,
    pub frame: u32,
    pub value: u8,
}
impl Packet {
    pub fn encode(self) -> [u8; SIZE] {
        let mut b = [0; SIZE];
        b[..4].copy_from_slice(b"FC19");
        b[4..8].copy_from_slice(&self.session.to_be_bytes());
        b[8] = self.sender;
        b[9..13].copy_from_slice(&self.ack.to_be_bytes());
        b[13..17].copy_from_slice(&self.frame.to_be_bytes());
        b[17] = self.value;
        b
    }
    pub fn decode(b: &[u8]) -> Option<Self> {
        if b.len() != SIZE || &b[..4] != b"FC19" || b[8] > 1 || b[17] > 3 {
            return None;
        }
        let packet = Self {
            session: u32::from_be_bytes(b[4..8].try_into().ok()?),
            sender: b[8],
            ack: u32::from_be_bytes(b[9..13].try_into().ok()?),
            frame: u32::from_be_bytes(b[13..17].try_into().ok()?),
            value: b[17],
        };
        if packet.frame == NO_INPUT && packet.value != 0 {
            return None;
        }
        Some(packet)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Receipt {
    New { correction: Option<(u32, u8)> },
    Duplicate,
    StaleOrFuture,
    AckOnly,
    Invalid,
    Conflict,
}

pub struct PeerWindow {
    ident: u8,
    session: u32,
    limit: u32,
    pub head: u32,
    pub confirmed: u32,
    pub peer_ack: u32,
    pub receive_next: u32,
    prediction: u8,
    local: BTreeMap<u32, u8>,
    remote: BTreeMap<u32, u8>,
    used: BTreeMap<u32, u8>,
}

impl PeerWindow {
    pub fn new(ident: u8, session: u32, limit: u32) -> Self {
        assert!(ident < 2 && limit < NO_INPUT - WINDOW);
        Self {
            ident,
            session,
            limit,
            head: 0,
            confirmed: 0,
            peer_ack: 0,
            receive_next: 0,
            prediction: 0,
            local: BTreeMap::new(),
            remote: BTreeMap::new(),
            used: BTreeMap::new(),
        }
    }
    pub fn can_step(&self) -> bool {
        self.head < self.limit
            && self.head - self.confirmed < WINDOW
            && self.head - self.peer_ack < WINDOW
    }
    pub fn advance(&mut self, own: u8) -> Option<(u8, u8, bool)> {
        if !self.can_step() || own > 3 {
            return None;
        }
        let predicted = !self.remote.contains_key(&self.head);
        let other = self
            .remote
            .get(&self.head)
            .copied()
            .unwrap_or(self.prediction);
        self.local.insert(self.head, own);
        self.used.insert(self.head, other);
        self.head += 1;
        Some(if self.ident == 0 {
            (own, other, predicted)
        } else {
            (other, own, predicted)
        })
    }
    pub fn packets(&self) -> Vec<Packet> {
        if self.local.is_empty() {
            return vec![Packet {
                session: self.session,
                sender: self.ident,
                ack: self.receive_next,
                frame: NO_INPUT,
                value: 0,
            }];
        }
        self.local
            .iter()
            .map(|(&frame, &value)| Packet {
                session: self.session,
                sender: self.ident,
                ack: self.receive_next,
                frame,
                value,
            })
            .collect()
    }
    pub fn receive(&mut self, p: Packet) -> Receipt {
        if p.session != self.session
            || p.sender != 1 - self.ident
            || p.ack > self.head
            || p.value > 3
            || (p.frame == NO_INPUT && p.value != 0)
        {
            return Receipt::Invalid;
        }
        let receipt = if p.frame == NO_INPUT {
            Receipt::AckOnly
        } else if let Some(&old) = self.remote.get(&p.frame) {
            if old != p.value {
                return Receipt::Conflict;
            }
            Receipt::Duplicate
        } else if p.frame < self.confirmed || p.frame >= self.limit.min(self.confirmed + WINDOW) {
            Receipt::StaleOrFuture
        } else {
            self.remote.insert(p.frame, p.value);
            let correction = self.used.get_mut(&p.frame).and_then(|prev| {
                if *prev == p.value {
                    None
                } else {
                    *prev = p.value;
                    Some((p.frame, p.value))
                }
            });
            Receipt::New { correction }
        };
        self.peer_ack = self.peer_ack.max(p.ack);
        self.local.retain(|&f, _| f >= self.peer_ack);
        while self.remote.contains_key(&self.receive_next) {
            self.receive_next += 1;
        }
        receipt
    }
    pub fn next_confirmable(&self) -> Option<u32> {
        if self.confirmed < self.head
            && self
                .remote
                .get(&self.confirmed)
                .is_some_and(|v| self.used.get(&self.confirmed) == Some(v))
        {
            Some(self.confirmed)
        } else {
            None
        }
    }
    /// Called only after the hardware has accepted confirmation of this frame.
    pub fn mark_confirmed(&mut self, frame: u32) {
        assert_eq!(self.next_confirmable(), Some(frame));
        self.prediction = self.remote[&frame];
        self.used.remove(&frame);
        self.confirmed += 1;
        self.remote
            .retain(|&f, _| f >= self.confirmed.saturating_sub(WINDOW));
        assert!(self.remote.len() <= 2 * WINDOW as usize);
    }
    pub fn unacked(&self) -> usize {
        self.local.len()
    }
    pub fn finished(&self) -> bool {
        self.head == self.limit && self.confirmed == self.limit && self.peer_ack == self.limit
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn packet(frame: u32, value: u8, ack: u32) -> Packet {
        Packet {
            session: 19,
            sender: 1,
            ack,
            frame,
            value,
        }
    }
    #[test]
    fn binary_packet_validation() {
        let p = packet(3, 2, 1);
        assert_eq!(Packet::decode(&p.encode()), Some(p));
        let mut b = p.encode();
        b[17] = 4;
        assert_eq!(Packet::decode(&b), None);
        let mut b = p.encode();
        b[0] = 0;
        assert_eq!(Packet::decode(&b), None);
        assert_eq!(Packet::decode(&p.encode()[..17]), None);
    }
    #[test]
    fn receipt_gap_and_correction() {
        let mut p = PeerWindow::new(0, 19, 20);
        assert_eq!(p.advance(2), Some((2, 0, true)));
        assert_eq!(p.advance(1), Some((1, 0, true)));
        assert_eq!(
            p.receive(packet(1, 3, 0)),
            Receipt::New {
                correction: Some((1, 3))
            }
        );
        assert_eq!(p.receive_next, 0);
        assert_eq!(p.next_confirmable(), None);
        assert_eq!(
            p.receive(packet(0, 1, 0)),
            Receipt::New {
                correction: Some((0, 1))
            }
        );
        assert_eq!(p.receive_next, 2);
        p.mark_confirmed(0);
        p.mark_confirmed(1);
        assert_eq!(p.receive(packet(1, 3, 1)), Receipt::Duplicate);
        assert_eq!(p.receive(packet(1, 1, 2)), Receipt::Conflict);
        assert_eq!(p.peer_ack, 1);
        assert_eq!(p.unacked(), 1);
    }
    #[test]
    fn both_windows_bounded_and_invalid_ack_cannot_discard() {
        let mut p = PeerWindow::new(0, 19, 20);
        for _ in 0..4 {
            assert!(p.advance(0).is_some());
        }
        assert!(!p.can_step());
        assert_eq!(p.receive(packet(NO_INPUT, 0, 5)), Receipt::Invalid);
        assert_eq!(p.unacked(), 4);
        for i in 0..4 {
            p.receive(packet(i, 0, 0));
            p.mark_confirmed(i);
        }
        assert!(!p.can_step()); // remote has not acknowledged our inputs
        assert_eq!(p.receive(packet(NO_INPUT, 0, 4)), Receipt::AckOnly);
        assert!(p.can_step());
        assert_eq!(p.receive(packet(9, 0, 4)), Receipt::StaleOrFuture);
    }
}
