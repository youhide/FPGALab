//! Exclusive extension session boundary. This is not an MMIO implementation.
//! The platform owner must serialize these operations with all other UIO work.
use rust_mailbox_driver::BusError;
use rust_mister_port::WordTransaction;

pub use serialized_uio::WordBus;
pub struct SerializedUio<T> {
    io: T,
    poisoned: bool,
}
impl<T> SerializedUio<T> {
    pub fn new(io: T) -> Self {
        Self {
            io,
            poisoned: false,
        }
    }
    pub fn io_mut(&mut self) -> &mut T {
        &mut self.io
    }
}
impl<T: WordBus> WordTransaction for SerializedUio<T> {
    fn exchange(&mut self, words: &[u16], replies: &mut [u16]) -> Result<(), BusError> {
        if self.poisoned {
            return Err(BusError::Broken);
        }
        if words.len() != replies.len()
            || !matches!(
                words,
                [0xf6a0, 0]
                    | [0xf6a1, _, _, 0x5aa5]
                    | [0xf6a2, 0, 0, 0x5aa5]
                    | [0xf6a3, 0, 0, 0x5aa5]
                    | [0xf6a4, _, _, 0x5aa5]
            )
        {
            return Err(BusError::Rejected);
        }
        // Since begin can fail after an ambiguous selection, poison rather
        // than guessing which session owns the bus.
        if let Err(error) = self.io.begin() {
            self.poisoned = true;
            return Err(if error == BusError::Uncertain {
                BusError::Broken
            } else {
                error
            });
        }
        let mut result = Ok(());
        for (w, r) in words.iter().zip(replies.iter_mut()) {
            match self.io.word(*w) {
                Ok(v) => *r = v,
                Err(e) => {
                    result = Err(e);
                    break;
                }
            }
        }
        // Cleanup runs exactly once after every successful begin, including
        // a transfer error. A failed deselect makes further use unsafe.
        if self.io.end().is_err() {
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        if matches!(result, Err(BusError::Reset | BusError::Broken)) {
            self.poisoned = true;
        }
        result
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::VecDeque;
    #[derive(Default)]
    struct Mock {
        log: Vec<u16>,
        begin_error: Option<BusError>,
        words: VecDeque<Result<u16, BusError>>,
        end_error: Option<BusError>,
    }
    impl WordBus for Mock {
        fn begin(&mut self) -> Result<(), BusError> {
            self.log.push(0xb001);
            self.begin_error.map_or(Ok(()), Err)
        }
        fn word(&mut self, w: u16) -> Result<u16, BusError> {
            self.log.push(w);
            self.words.pop_front().unwrap_or(Ok(0))
        }
        fn end(&mut self) -> Result<(), BusError> {
            self.log.push(0xe001);
            self.end_error.map_or(Ok(()), Err)
        }
    }
    #[test]
    fn normal_sequence() {
        let mut a = SerializedUio::new(Mock {
            words: vec![Ok(0x464c), Ok(2)].into(),
            ..Default::default()
        });
        let mut r = [0; 2];
        assert_eq!(a.exchange(&[0xf6a0, 0], &mut r), Ok(()));
        assert_eq!(r, [0x464c, 2]);
        assert_eq!(a.io.log, vec![0xb001, 0xf6a0, 0, 0xe001]);
    }
    #[test]
    fn uncertain_transfer_always_ends() {
        let mut a = SerializedUio::new(Mock {
            words: vec![Ok(0), Err(BusError::Uncertain)].into(),
            ..Default::default()
        });
        let mut r = [0; 4];
        assert_eq!(
            a.exchange(&[0xf6a1, 1, 2, 0x5aa5], &mut r),
            Err(BusError::Uncertain)
        );
        assert_eq!(a.io.log, vec![0xb001, 0xf6a1, 1, 0xe001]);
        assert_eq!(a.exchange(&[0xf6a1, 1, 2, 0x5aa5], &mut r), Ok(()));
    }
    #[test]
    fn failed_end_poisoned() {
        let mut a = SerializedUio::new(Mock {
            end_error: Some(BusError::Uncertain),
            ..Default::default()
        });
        let mut r = [0; 4];
        assert_eq!(
            a.exchange(&[0xf6a2, 0, 0, 0x5aa5], &mut r),
            Err(BusError::Broken)
        );
        assert_eq!(
            a.exchange(&[0xf6a2, 0, 0, 0x5aa5], &mut r),
            Err(BusError::Broken)
        );
        assert_eq!(a.io.log.len(), 6);
    }
    #[test]
    fn ambiguous_begin_never_retries() {
        let mut a = SerializedUio::new(Mock {
            begin_error: Some(BusError::Uncertain),
            ..Default::default()
        });
        let mut r = [0; 2];
        assert_eq!(a.exchange(&[0xf6a0, 0], &mut r), Err(BusError::Broken));
        assert_eq!(a.exchange(&[0xf6a0, 0], &mut r), Err(BusError::Broken));
        assert_eq!(a.io.log, vec![0xb001]);
    }
    #[test]
    fn invalid_frame_no_bus() {
        let mut a = SerializedUio::new(Mock::default());
        let mut r = [0; 2];
        assert_eq!(a.exchange(&[0x0001, 0], &mut r), Err(BusError::Rejected));
        assert_eq!(
            a.exchange(&[0xf6a1, 0, 0], &mut [0; 3]),
            Err(BusError::Rejected)
        );
        assert!(a.io.log.is_empty());
    }
}
