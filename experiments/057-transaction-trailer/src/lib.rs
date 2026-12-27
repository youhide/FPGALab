//! V2 codec: success requires both an operation marker and trailer.
mod owner;
pub use owner::{SerializedUio, WordBus};
use rust_gp_driver::Port;
use rust_mailbox_driver::BusError;
use rust_mister_port::WordTransaction;

pub struct MisterPort<T> {
    io: T,
    poisoned: bool,
}
impl<T: WordTransaction> MisterPort<T> {
    pub fn attach(mut io: T) -> Result<Self, BusError> {
        let mut r = [0; 2];
        io.exchange(&[0xf6a0, 0], &mut r)?;
        if r != [0x464c, 2] {
            return Err(BusError::Rejected);
        }
        Ok(Self {
            io,
            poisoned: false,
        })
    }
    pub fn io_mut(&mut self) -> &mut T {
        &mut self.io
    }
    fn broken<R>(&mut self) -> Result<R, BusError> {
        self.poisoned = true;
        Err(BusError::Broken)
    }
    fn exchange(&mut self, words: &[u16], r: &mut [u16]) -> Result<(), BusError> {
        if self.poisoned {
            return Err(BusError::Broken);
        }
        let result = self.io.exchange(words, r);
        if matches!(result, Err(BusError::Reset | BusError::Broken)) {
            self.poisoned = true;
        }
        result
    }
}
impl<T: WordTransaction> Port for MisterPort<T> {
    fn publish(&mut self, word: u32) -> Result<(), BusError> {
        let mut r = [0; 4];
        self.exchange(&[0xf6a1, word as u16, (word >> 16) as u16, 0x5aa5], &mut r)?;
        match r {
            [0x4c57, 0, 0, 0x434d] => Ok(()),
            [0x4c57, 0, 0, 0xe001] => Err(BusError::Rejected),
            _ => self.broken(),
        }
    }
    fn observe(&mut self) -> Result<u32, BusError> {
        let mut r = [0; 4];
        self.exchange(&[0xf6a2, 0, 0, 0x5aa5], &mut r)?;
        if r[0] != 0x4c52 || r[3] != 0x434d {
            return self.broken();
        }
        Ok(u32::from(r[1]) | u32::from(r[2]) << 16)
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::VecDeque;
    struct Mock {
        responses: VecDeque<Vec<u16>>,
        calls: usize,
    }
    impl WordTransaction for Mock {
        fn exchange(&mut self, _: &[u16], r: &mut [u16]) -> Result<(), BusError> {
            self.calls += 1;
            r.copy_from_slice(&self.responses.pop_front().unwrap());
            Ok(())
        }
    }
    fn port(replies: Vec<Vec<u16>>) -> MisterPort<Mock> {
        MisterPort::attach(Mock {
            responses: std::iter::once(vec![0x464c, 2]).chain(replies).collect(),
            calls: 0,
        })
        .unwrap()
    }
    #[test]
    fn exact_markers_and_atomic_response() {
        let mut p = port(vec![
            vec![0x4c57, 0, 0, 0x434d],
            vec![0x4c52, 0x1234, 0x8765, 0x434d],
        ]);
        assert_eq!(p.publish(0x80001234), Ok(()));
        assert_eq!(p.observe(), Ok(0x87651234));
    }
    #[test]
    fn zero_or_partial_frame_poisoned() {
        for response in [
            vec![0, 0, 0, 0],
            vec![0x4c57, 0, 0, 0],
            vec![0x4c57, 0, 0, 0xe002],
        ] {
            let mut p = port(vec![response]);
            assert_eq!(p.publish(0x8000), Err(BusError::Broken));
            assert_eq!(p.observe(), Err(BusError::Broken));
            assert_eq!(p.io.calls, 2);
        }
        let mut p = port(vec![vec![0x4c52, 0x1234, 0, 0]]);
        assert_eq!(p.observe(), Err(BusError::Broken));
        assert_eq!(p.publish(0), Err(BusError::Broken));
        assert_eq!(p.io.calls, 2);
    }
    #[test]
    fn prior_codec_accepts_all_zero_response_but_v2_does_not() {
        let mut old = rust_mister_port::MisterPort::attach(Mock {
            responses: vec![vec![0x464c, 1], vec![0, 0, 0], vec![0, 0, 0]].into(),
            calls: 0,
        })
        .unwrap();
        assert_eq!(old.publish(0x80000000), Ok(()));
        assert_eq!(old.observe(), Ok(0));
        let mut new = port(vec![vec![0, 0, 0, 0]]);
        assert_eq!(new.publish(0x80000000), Err(BusError::Broken));
    }
    #[test]
    fn incompatible_version() {
        assert!(matches!(
            MisterPort::attach(Mock {
                responses: vec![vec![0x464c, 1]].into(),
                calls: 0
            }),
            Err(BusError::Rejected)
        ));
    }
    #[test]
    fn explicit_busy_is_not_corrupt() {
        let mut p = port(vec![vec![0x4c57, 0, 0, 0xe001], vec![0x4c52, 0, 0, 0x434d]]);
        assert_eq!(p.publish(0), Err(BusError::Rejected));
        assert_eq!(p.observe(), Ok(0));
    }
}
