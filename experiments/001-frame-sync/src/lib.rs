//! A platform-independent, integer-only rally machine.
//! A checkpoint includes every bit of gameplay state.

use std::collections::VecDeque;

pub const UP: u8 = 1;
pub const DOWN: u8 = 2;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct State {
    pub frame: u32,
    pub left: u8,
    pub right: u8,
    pub x: u8,
    pub y: u8,
    pub east: bool,
    pub south: bool,
    pub left_score: u16,
    pub right_score: u16,
}

impl Default for State {
    fn default() -> Self {
        Self {
            frame: 0,
            left: 48,
            right: 48,
            x: 80,
            y: 60,
            east: true,
            south: true,
            left_score: 0,
            right_score: 0,
        }
    }
}

fn paddle(y: u8, input: u8) -> u8 {
    match input & 3 {
        UP => y.saturating_sub(2),
        DOWN => y.saturating_add(2).min(96),
        _ => y,
    }
}

impl State {
    pub fn tick(&mut self, inputs: [u8; 2]) {
        self.frame = self.frame.wrapping_add(1);
        self.left = paddle(self.left, inputs[0]);
        self.right = paddle(self.right, inputs[1]);
        if self.y == 0 {
            self.south = true;
        }
        if self.y == 119 {
            self.south = false;
        }
        self.y = if self.south { self.y + 1 } else { self.y - 1 };
        let hits = |p: u8| (p..p + 24).contains(&self.y);
        if !self.east && self.x == 8 && hits(self.left) {
            self.east = true;
        } else if self.east && self.x == 151 && hits(self.right) {
            self.east = false;
        }
        if self.east && self.x == 159 {
            self.left_score = self.left_score.wrapping_add(1);
            self.x = 80;
            self.y = 60;
            self.east = false;
        } else if !self.east && self.x == 0 {
            self.right_score = self.right_score.wrapping_add(1);
            self.x = 80;
            self.y = 60;
            self.east = true;
        } else {
            self.x = if self.east { self.x + 1 } else { self.x - 1 };
        }
    }

    /// Canonical 128-bit checkpoint; use little-endian bytes on the wire.
    pub fn word(self) -> u128 {
        u128::from(self.frame)
            | (u128::from(self.left) << 32)
            | (u128::from(self.right) << 40)
            | (u128::from(self.x) << 48)
            | (u128::from(self.y) << 56)
            | (u128::from(self.east) << 64)
            | (u128::from(self.south) << 65)
            | (u128::from(self.left_score) << 72)
            | (u128::from(self.right_score) << 88)
    }

    pub fn from_word(word: u128) -> Option<Self> {
        let state = Self {
            frame: word as u32,
            left: (word >> 32) as u8,
            right: (word >> 40) as u8,
            x: (word >> 48) as u8,
            y: (word >> 56) as u8,
            east: (word >> 64) & 1 != 0,
            south: (word >> 65) & 1 != 0,
            left_score: (word >> 72) as u16,
            right_score: (word >> 88) as u16,
        };
        (state.word() == word
            && state.left <= 96
            && state.right <= 96
            && state.x <= 159
            && state.y <= 119)
            .then_some(state)
    }
}

#[derive(Clone, Copy)]
struct Record {
    before: State,
    input: [u8; 2],
}

/// Bounded, in-memory software rollback. No video/audio is part of this experiment.
pub struct Timeline {
    pub state: State,
    history: VecDeque<Record>,
    capacity: usize,
}

impl Timeline {
    pub fn new(capacity: usize) -> Self {
        Self {
            state: State::default(),
            history: VecDeque::new(),
            capacity,
        }
    }

    pub fn advance(&mut self, input: [u8; 2]) {
        if self.capacity > 0 {
            if self.history.len() == self.capacity {
                self.history.pop_front();
            }
            self.history.push_back(Record {
                before: self.state,
                input,
            });
        }
        self.state.tick(input);
    }

    /// Revise one player's input before the numbered tick, then replay.
    /// Returns false without mutation if the frame is outside the retained history.
    pub fn correct(&mut self, frame: u32, player: usize, input: u8) -> bool {
        if player > 1 {
            return false;
        }
        let Some(pos) = self.history.iter().position(|r| r.before.frame == frame) else {
            return false;
        };
        self.history[pos].input[player] = input & 3;
        self.state = self.history[pos].before;
        for r in self.history.iter_mut().skip(pos) {
            r.before = self.state;
            self.state.tick(r.input);
        }
        true
    }
}

/// Fixed-width demo packet. It is deliberately not an authenticated internet protocol.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct FrameInput {
    pub session: u64,
    pub frame: u32,
    pub player: u8,
    pub buttons: u8,
}
impl FrameInput {
    pub const LEN: usize = 18;
    pub fn encode(self) -> [u8; Self::LEN] {
        let mut b = [0; Self::LEN];
        b[..4].copy_from_slice(b"FL01");
        b[4..12].copy_from_slice(&self.session.to_le_bytes());
        b[12..16].copy_from_slice(&self.frame.to_le_bytes());
        b[16] = self.player;
        b[17] = self.buttons;
        b
    }
    pub fn decode(b: &[u8]) -> Option<Self> {
        if b.len() != Self::LEN || &b[..4] != b"FL01" || b[16] > 1 || b[17] > 3 {
            return None;
        }
        Some(Self {
            session: u64::from_le_bytes(b[4..12].try_into().ok()?),
            frame: u32::from_le_bytes(b[12..16].try_into().ok()?),
            player: b[16],
            buttons: b[17],
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn checkpoint_is_canonical_and_rejects_invalid_fields() {
        let s = State::default();
        assert_eq!(State::from_word(s.word()), Some(s));
        assert_eq!(State::from_word(s.word() | (1 << 127)), None);
        assert_eq!(
            State::from_word((s.word() & !(255 << 32)) | (97 << 32)),
            None
        );
    }

    #[test]
    fn paddles_clamp_and_conflicting_buttons_are_neutral() {
        let mut s = State::default();
        for _ in 0..100 {
            s.tick([UP, DOWN]);
        }
        assert_eq!((s.left, s.right), (0, 96));
        s.tick([UP | DOWN, UP | DOWN]);
        assert_eq!((s.left, s.right), (0, 96));
    }

    #[test]
    fn collision_goal_and_wrap() {
        let mut s = State {
            x: 151,
            y: 60,
            ..State::default()
        };
        s.tick([0, 0]);
        assert_eq!((s.x, s.east), (150, false));
        s.x = 159;
        s.east = true;
        s.left_score = u16::MAX;
        s.frame = u32::MAX;
        s.tick([0, 0]);
        assert_eq!((s.x, s.frame, s.left_score), (80, 0, 0));
    }

    #[test]
    fn delayed_and_reordered_inputs_converge() {
        let mut expected = State::default();
        let mut peer = Timeline::new(32);
        for n in 0..1000u32 {
            let remote = |f: u32| ((f * 7 + f / 13) % 4) as u8;
            expected.tick([0, remote(n)]);
            peer.advance([0, 0]);
            // Inputs arrive in reverse order, as a batch, every eleven ticks.
            if n % 11 == 10 || n == 999 {
                for frame in ((n / 11 * 11)..=n).rev() {
                    assert!(peer.correct(frame, 1, remote(frame)));
                }
                assert_eq!(peer.state, expected);
            }
        }
        let before = peer.state;
        assert!(!peer.correct(0, 1, UP));
        assert!(!peer.correct(999, 2, DOWN));
        assert_eq!(peer.state, before);
        assert_eq!(peer.history.len(), 32);
    }

    #[test]
    fn packet_round_trip_and_rejects_bad_input() {
        let p = FrameInput {
            session: 42,
            frame: 99,
            player: 1,
            buttons: UP,
        };
        let mut bytes = p.encode();
        assert_eq!(FrameInput::decode(&bytes), Some(p));
        bytes[17] = 4;
        assert_eq!(FrameInput::decode(&bytes), None);
        assert_eq!(FrameInput::decode(&bytes[..17]), None);
    }
}
