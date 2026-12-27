//! Board-neutral host codec for the FPGALab MiSTer extension framing.
//! A future platform adapter must serialize each transaction with the
//! framework's normal HPS I/O and always end its bus session on errors.
use rust_gp_driver::Port;
use rust_mailbox_driver::BusError;

const ID: u16 = 0xf6a0;
const WRITE: u16 = 0xf6a1;
const READ: u16 = 0xf6a2;

pub trait WordTransaction {
    /// Begin one exclusive I/O session, exchange each 16-bit word, and end
    /// the session even if an uncertain receipt or other error occurs.
    fn exchange(&mut self, words: &[u16], replies: &mut [u16]) -> Result<(), BusError>;
}

pub struct MisterPort<T> {
    io: T,
}
impl<T: WordTransaction> MisterPort<T> {
    pub fn attach(mut io: T) -> Result<Self, BusError> {
        let mut replies = [0; 2];
        io.exchange(&[ID, 0], &mut replies)?;
        if replies != [0x464c, 1] {
            return Err(BusError::Rejected);
        }
        Ok(Self { io })
    }
    pub fn io_mut(&mut self) -> &mut T {
        &mut self.io
    }
}
impl<T: WordTransaction> Port for MisterPort<T> {
    fn publish(&mut self, word: u32) -> Result<(), BusError> {
        let mut replies = [0; 3];
        self.io
            .exchange(&[WRITE, word as u16, (word >> 16) as u16], &mut replies)?;
        match replies {
            [0, 0, 0] => Ok(()),
            [0, 0, 0xe001] => Err(BusError::Rejected),
            _ => Err(BusError::Broken),
        }
    }
    fn observe(&mut self) -> Result<u32, BusError> {
        let mut replies = [0; 3];
        self.io.exchange(&[READ, 0, 0], &mut replies)?;
        if replies[0] != 0 {
            return Err(BusError::Broken);
        }
        Ok(u32::from(replies[1]) | (u32::from(replies[2]) << 16))
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::VecDeque;
    struct Mock {
        requests: Vec<Vec<u16>>,
        replies: VecDeque<Result<Vec<u16>, BusError>>,
    }
    impl WordTransaction for Mock {
        fn exchange(&mut self, words: &[u16], replies: &mut [u16]) -> Result<(), BusError> {
            self.requests.push(words.to_vec());
            let r = self.replies.pop_front().unwrap()?;
            if r.len() != replies.len() {
                return Err(BusError::Broken);
            }
            replies.copy_from_slice(&r);
            Ok(())
        }
    }
    fn mock(replies: Vec<Result<Vec<u16>, BusError>>) -> Mock {
        Mock {
            requests: Vec::new(),
            replies: replies.into(),
        }
    }
    #[test]
    fn exact_phases() {
        let mut p = MisterPort::attach(mock(vec![
            Ok(vec![0x464c, 1]),
            Ok(vec![0, 0, 0]),
            Ok(vec![0, 0x4567, 0x8123]),
        ]))
        .unwrap();
        p.publish(0x89abcdef).unwrap();
        assert_eq!(p.observe(), Ok(0x81234567));
        assert_eq!(
            p.io.requests,
            vec![vec![ID, 0], vec![WRITE, 0xcdef, 0x89ab], vec![READ, 0, 0]]
        );
    }
    #[test]
    fn refuses_ordinary_framework_reply() {
        assert!(matches!(
            MisterPort::attach(mock(vec![Ok(vec![0xbeef, 0xbeef])])),
            Err(BusError::Rejected)
        ));
    }
    #[test]
    fn retries_are_decided_by_gp_layer() {
        let mut p = MisterPort::attach(mock(vec![
            Ok(vec![0x464c, 1]),
            Err(BusError::Uncertain),
            Ok(vec![0, 0, 0]),
        ]))
        .unwrap();
        let request = 0x80123456;
        assert_eq!(p.publish(request), Err(BusError::Uncertain));
        p.publish(request).unwrap();
        assert_eq!(p.io.requests[1], p.io.requests[2]);
    }
    #[test]
    fn rejects_busy() {
        let mut p =
            MisterPort::attach(mock(vec![Ok(vec![0x464c, 1]), Ok(vec![0, 0, 0xe001])])).unwrap();
        assert_eq!(p.publish(0x80000000), Err(BusError::Rejected));
    }
    #[test]
    fn rejects_invalid_read_prefix() {
        let mut p = MisterPort::attach(mock(vec![Ok(vec![0x464c, 1]), Ok(vec![1, 0, 0])])).unwrap();
        assert_eq!(p.observe(), Err(BusError::Broken));
    }
}
