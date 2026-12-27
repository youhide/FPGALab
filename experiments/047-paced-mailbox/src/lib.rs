//! Adaptive waiting at the mailbox status-poll boundary. No transport
//! protocol changes, and no unbounded busy loop or guessed completion.
use rust_mailbox_driver::{Bus, BusError};
pub trait WaitProgress {
    fn wait_us(&mut self, microseconds: u32) -> Result<(), BusError>;
}
pub struct PacedBus<B> {
    inner: B,
    minimum: u32,
    maximum: u32,
    next: u32,
    waits: u32,
    waited_us: u64,
}
impl<B> PacedBus<B> {
    pub fn new(inner: B, minimum: u32, maximum: u32) -> Result<Self, BusError> {
        if minimum == 0 || maximum < minimum {
            return Err(BusError::Rejected);
        }
        Ok(Self {
            inner,
            minimum,
            maximum,
            next: minimum,
            waits: 0,
            waited_us: 0,
        })
    }
    pub fn inner_mut(&mut self) -> &mut B {
        &mut self.inner
    }
    pub fn wait_stats(&self) -> (u32, u64) {
        (self.waits, self.waited_us)
    }
}
impl<B: Bus + WaitProgress> Bus for PacedBus<B> {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        let value = self.inner.read(word)?;
        if word == 0 {
            if value & 1 != 0 {
                self.inner.wait_us(self.next)?;
                self.waits += 1;
                self.waited_us += u64::from(self.next);
                self.next = self.next.saturating_mul(2).min(self.maximum);
            } else {
                self.next = self.minimum;
            }
        }
        Ok(value)
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.inner.write(word, value)?;
        if word == 6 {
            self.next = self.minimum;
        }
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::VecDeque;
    #[derive(Default)]
    struct Mock {
        status: VecDeque<Result<u32, BusError>>,
        waits: Vec<u32>,
    }
    impl Bus for Mock {
        fn read(&mut self, _: u8) -> Result<u32, BusError> {
            self.status.pop_front().unwrap_or(Ok(0))
        }
        fn write(&mut self, _: u8, _: u32) -> Result<(), BusError> {
            Ok(())
        }
    }
    impl WaitProgress for Mock {
        fn wait_us(&mut self, n: u32) -> Result<(), BusError> {
            self.waits.push(n);
            Ok(())
        }
    }
    #[test]
    fn bounded_backoff_and_reset() {
        let mut b = PacedBus::new(
            Mock {
                status: vec![Ok(1), Ok(1), Ok(1), Ok(1), Ok(1), Ok(0), Ok(1), Ok(1)].into(),
                ..Default::default()
            },
            2,
            8,
        )
        .unwrap();
        for _ in 0..7 {
            b.read(0).unwrap();
        }
        b.write(6, 7).unwrap();
        b.read(0).unwrap();
        assert_eq!(b.inner.waits, vec![2, 4, 8, 8, 8, 2, 2]);
        assert_eq!(b.wait_stats(), (7, 34));
    }
    #[test]
    fn other_registers_do_not_delay() {
        let mut b = PacedBus::new(
            Mock {
                status: vec![Ok(1), Ok(1), Err(BusError::Reset)].into(),
                ..Default::default()
            },
            2,
            128,
        )
        .unwrap();
        b.read(4).unwrap();
        b.read(0).unwrap();
        assert_eq!(b.read(0), Err(BusError::Reset));
        assert_eq!(b.inner.waits, vec![2]);
    }
    #[test]
    fn rejects_unbounded_configuration() {
        assert!(PacedBus::new(Mock::default(), 0, 128).is_err());
        assert!(PacedBus::new(Mock::default(), 128, 2).is_err());
    }
}
