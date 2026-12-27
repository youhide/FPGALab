//! V3 codec: arm explicitly against the core-local reset generation.
mod owner;
pub use owner::{SerializedUio, WordBus};
use rust_gp_driver::Port;
use rust_mailbox_driver::BusError;
use rust_mister_port::WordTransaction;

pub struct MisterPort<T> {
    io: T,
    poisoned: bool,
    epoch: u32,
}
impl<T: WordTransaction> MisterPort<T> {
    pub fn attach(mut io: T) -> Result<Self, BusError> {
        let mut id = [0; 2];
        io.exchange(&[0xf6a0, 0], &mut id)?;
        if id != [0x464c, 3] {
            return Err(BusError::Rejected);
        }
        let mut generation = [0; 4];
        io.exchange(&[0xf6a3, 0, 0, 0x5aa5], &mut generation)?;
        if generation[0] != 0x4c45 || generation[3] != 0x434d {
            return Err(BusError::Broken);
        }
        let epoch = u32::from(generation[1]) | u32::from(generation[2]) << 16;
        if epoch == 0 {
            return Err(BusError::Rejected);
        }
        let mut arm = [0; 4];
        io.exchange(
            &[0xf6a4, epoch as u16, (epoch >> 16) as u16, 0x5aa5],
            &mut arm,
        )?;
        if arm != [0x4c41, 0, 0, 0x434d] {
            return Err(BusError::Reset);
        }
        Ok(Self {
            io,
            poisoned: false,
            epoch,
        })
    }
    pub fn epoch(&self) -> u32 {
        self.epoch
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
        replies: VecDeque<Vec<u16>>,
        requests: Vec<Vec<u16>>,
    }
    impl WordTransaction for Mock {
        fn exchange(&mut self, w: &[u16], r: &mut [u16]) -> Result<(), BusError> {
            self.requests.push(w.to_vec());
            r.copy_from_slice(&self.replies.pop_front().unwrap());
            Ok(())
        }
    }
    fn m(v: Vec<Vec<u16>>) -> Mock {
        Mock {
            replies: v.into(),
            requests: vec![],
        }
    }
    #[test]
    fn exact_attach_and_poison_on_unknown_reset() {
        let mut p = MisterPort::attach(m(vec![
            vec![0x464c, 3],
            vec![0x4c45, 0x1234, 0x5678, 0x434d],
            vec![0x4c41, 0, 0, 0x434d],
            vec![0xe003, 0xe002, 0xe002, 0xe002],
        ]))
        .unwrap();
        assert_eq!(p.epoch(), 0x56781234);
        assert_eq!(p.io.requests[2], vec![0xf6a4, 0x1234, 0x5678, 0x5aa5]);
        assert_eq!(p.publish(0x80000000), Err(BusError::Broken));
        assert_eq!(p.observe(), Err(BusError::Broken));
        assert_eq!(p.io.requests.len(), 4);
    }
    #[test]
    fn refuse_incompatible_or_exhausted_query() {
        assert!(matches!(
            MisterPort::attach(m(vec![vec![0x464c, 2]])),
            Err(BusError::Rejected)
        ));
        assert!(matches!(
            MisterPort::attach(m(vec![
                vec![0x464c, 3],
                vec![0x4c45, 0xffff, 0xffff, 0xe003]
            ])),
            Err(BusError::Broken)
        ));
    }
    #[test]
    fn stale_arm_cannot_attach() {
        assert!(matches!(
            MisterPort::attach(m(vec![
                vec![0x464c, 3],
                vec![0x4c45, 1, 0, 0x434d],
                vec![0x4c41, 0, 0, 0xe003]
            ])),
            Err(BusError::Reset)
        ));
    }
}
