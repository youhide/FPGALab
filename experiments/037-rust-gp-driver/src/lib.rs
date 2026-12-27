//! Host-side, board-neutral GP segment driver. A physical adapter must establish
//! payload before toggling request, preserve it until ACK, and report resets.
//! This layer deliberately does not access /dev/mem or any hardware registers.
use rust_mailbox_driver::{Bus, BusError};

pub trait Port {
    /// Establish payload, toggle request, then hold the entire word. Retrying
    /// the same word is allowed; changing it during an outstanding request is not.
    fn publish(&mut self, word: u32) -> Result<(), BusError>;
    /// Observe a stable synchronized response (or report transport uncertainty).
    fn observe(&mut self) -> Result<u32, BusError>;
}

pub struct GpBus<P> {
    port: P,
    phase: bool,
    max_polls: usize,
    poisoned: bool,
    retries: u32,
}

impl<P: Port> GpBus<P> {
    /// The caller must establish a fresh, quiescent GP session first. An
    /// arbitrary live connection cannot be safely adopted from a toggle alone.
    pub fn connect(mut port: P, max_polls: usize) -> Result<Self, BusError> {
        if max_polls == 0 {
            return Err(BusError::Rejected);
        }
        let initial = port.observe()?;
        if initial & 0x7fff_ffff != 0 {
            return Err(BusError::Rejected);
        }
        Ok(Self {
            port,
            phase: initial >> 31 != 0,
            max_polls,
            poisoned: false,
            retries: 0,
        })
    }

    pub fn retries(&self) -> u32 {
        self.retries
    }

    pub fn port_mut(&mut self) -> &mut P {
        &mut self.port
    }

    fn poison<T>(&mut self, error: BusError) -> Result<T, BusError> {
        self.poisoned = true;
        Err(error)
    }

    fn segment(&mut self, kind: u8, body: u32) -> Result<u16, BusError> {
        if self.poisoned {
            return Err(BusError::Broken);
        }
        if kind > 7 || body > 0x0fff_ffff {
            return Err(BusError::Rejected);
        }
        let phase = !self.phase;
        let request = (u32::from(phase) << 31) | (u32::from(kind) << 28) | body;
        // A bounded uncertain publish retry always retransmits the *same*
        // toggle and payload. When exhausted, leave the session poisoned.
        let mut sent = false;
        for _ in 0..self.max_polls {
            match self.port.publish(request) {
                Ok(()) => {
                    sent = true;
                    break;
                }
                Err(BusError::Uncertain) => self.retries += 1,
                Err(error) => return self.poison(error),
            }
        }
        if !sent {
            return self.poison(BusError::Broken);
        }
        for _ in 0..self.max_polls {
            let response = match self.port.observe() {
                Ok(response) => response,
                Err(BusError::Uncertain) => {
                    self.retries += 1;
                    continue;
                }
                Err(error) => return self.poison(error),
            };
            if (response >> 31 != 0) != phase {
                continue;
            }
            self.phase = phase;
            if response & 0x0fff_0000 != 0 {
                return self.poison(BusError::Broken);
            }
            return match (response >> 28) & 7 {
                0 => Ok(response as u16),
                1 => Err(BusError::Rejected),
                // Malformed/state errors indicate a protocol/session failure.
                _ => self.poison(BusError::Broken),
            };
        }
        // Do not let the outer mailbox driver blindly restart a half-sent
        // operation with a new toggle. Reset/reconnect is now necessary.
        self.poison(BusError::Broken)
    }
}

impl<P: Port> Bus for GpBus<P> {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        if word >= 64 {
            return Err(BusError::Rejected);
        }
        let lo = self.segment(0, u32::from(word))?;
        let hi = self.segment(3, 0)?;
        Ok(u32::from(lo) | (u32::from(hi) << 16))
    }

    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        if word >= 64 {
            return Err(BusError::Rejected);
        }
        self.segment(1, (u32::from(word) << 16) | (value & 0xffff))?;
        self.segment(2, value >> 16)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::VecDeque;

    #[derive(Default)]
    struct Mock {
        sent: Vec<u32>,
        puts: VecDeque<Result<(), BusError>>,
        observations: VecDeque<Result<u32, BusError>>,
    }
    impl Port for Mock {
        fn publish(&mut self, word: u32) -> Result<(), BusError> {
            self.sent.push(word);
            self.puts.pop_front().unwrap_or(Ok(()))
        }
        fn observe(&mut self) -> Result<u32, BusError> {
            self.observations.pop_front().unwrap_or(Ok(0))
        }
    }
    fn bus(
        observations: Vec<Result<u32, BusError>>,
        puts: Vec<Result<(), BusError>>,
    ) -> GpBus<Mock> {
        GpBus::connect(
            Mock {
                observations: observations.into(),
                puts: puts.into(),
                ..Default::default()
            },
            4,
        )
        .unwrap()
    }

    #[test]
    fn nonbaseline_response_cannot_be_adopted() {
        let port = Mock {
            observations: vec![Ok(0x8000_0001)].into(),
            ..Default::default()
        };
        assert!(matches!(GpBus::connect(port, 4), Err(BusError::Rejected)));
    }
    #[test]
    fn uncertain_receipt_retries_identical_toggle_and_payload() {
        let mut b = bus(
            vec![
                Ok(0),
                Err(BusError::Uncertain),
                Ok(0x8000_1234),
                Ok(0x0000_abcd),
            ],
            vec![Err(BusError::Uncertain), Ok(()), Ok(())],
        );
        assert_eq!(b.read(4), Ok(0xabcd1234));
        assert_eq!(b.port.sent, vec![0x8000_0004, 0x8000_0004, 0x3000_0000]);
        assert_eq!(b.retries(), 2);
    }
    #[test]
    fn timeout_never_starts_a_new_segment() {
        let mut b = bus(vec![Ok(0)], vec![]);
        assert_eq!(b.read(2), Err(BusError::Broken));
        assert_eq!(b.write(2, 0x12345678), Err(BusError::Broken));
        assert_eq!(b.port.sent, vec![0x8000_0002]);
    }
    #[test]
    fn reset_poisoned_mid_write() {
        let mut b = bus(vec![Ok(0), Ok(0x8000_0000), Err(BusError::Reset)], vec![]);
        assert_eq!(b.write(3, 0x12345678), Err(BusError::Reset));
        assert_eq!(b.write(3, 0x12345678), Err(BusError::Broken));
        assert_eq!(b.port.sent, vec![0x9003_5678, 0x2000_1234]);
    }
    #[test]
    fn rejects_bad_word_without_transport() {
        let mut b = bus(vec![Ok(0)], vec![]);
        assert_eq!(b.read(64), Err(BusError::Rejected));
        assert_eq!(b.write(64, 0), Err(BusError::Rejected));
        assert!(b.port.sent.is_empty());
    }
    #[test]
    fn malformed_ack_is_a_session_failure() {
        let mut b = bus(vec![Ok(0), Ok(0x8001_0000)], vec![]);
        assert_eq!(b.read(0), Err(BusError::Broken));
        assert_eq!(b.read(0), Err(BusError::Broken));
        assert_eq!(b.port.sent.len(), 1);
    }
    #[test]
    fn explicit_bus_error_consumes_only_that_segment() {
        let mut b = bus(
            vec![Ok(0), Ok(0x9000_0000), Ok(0x0000_1111), Ok(0x8000_2222)],
            vec![],
        );
        assert_eq!(b.read(63), Err(BusError::Rejected));
        assert_eq!(b.read(0), Ok(0x2222_1111));
        assert_eq!(b.port.sent, vec![0x8000_003f, 0x0000_0000, 0xb000_0000]);
    }
}
