//! A reset/reconfiguration generation belongs to the exclusive platform
//! bus owner, not the guest driver. Generation changes invalidate receipts.
use rust_mailbox_driver::BusError;
use transaction_trailer::WordBus;

pub trait EpochWordBus: WordBus {
    /// A monotonically advancing, never-reused generation supplied by the
    /// platform owner. This is not a hardware reset detector.
    fn generation(&self) -> u64;
}
pub struct EpochGuard<T> {
    io: T,
    generation: u64,
    selected: bool,
    poisoned: bool,
}
impl<T: EpochWordBus> EpochGuard<T> {
    pub fn new(io: T) -> Self {
        let generation = io.generation();
        Self {
            io,
            generation,
            selected: false,
            poisoned: false,
        }
    }
    fn check(&mut self) -> Result<(), BusError> {
        if self.poisoned {
            return Err(BusError::Broken);
        }
        if self.io.generation() != self.generation {
            self.poisoned = true;
            return Err(BusError::Reset);
        }
        Ok(())
    }
}
impl<T: EpochWordBus> WordBus for EpochGuard<T> {
    fn begin(&mut self) -> Result<(), BusError> {
        self.check()?;
        if self.selected {
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        self.io.begin()?;
        self.selected = true;
        if let Err(e) = self.check() {
            // An acquisition that crosses an epoch is still released here:
            // the outer owner sees begin failure and must not end twice.
            self.selected = false;
            if self.io.end().is_err() {
                return Err(BusError::Broken);
            }
            return Err(e);
        }
        Ok(())
    }
    fn word(&mut self, value: u16) -> Result<u16, BusError> {
        self.check()?;
        if !self.selected {
            return Err(BusError::Broken);
        }
        let result = self.io.word(value);
        // A reset supersedes even a seemingly successful word or uncertainty.
        self.check()?;
        result
    }
    fn end(&mut self) -> Result<(), BusError> {
        if !self.selected {
            return Err(BusError::Broken);
        }
        self.selected = false;
        // Always deselect first, even when word() has poisoned the epoch.
        if self.io.end().is_err() {
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        if self.io.generation() != self.generation {
            self.poisoned = true;
            return Err(BusError::Reset);
        }
        Ok(())
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    use rust_mister_port::WordTransaction;
    use std::{cell::RefCell, rc::Rc};
    use transaction_trailer::SerializedUio;
    #[derive(Default)]
    struct State {
        generation: u64,
        calls: Vec<u8>,
        reset_at: Option<usize>,
    }
    #[derive(Clone)]
    struct Mock(Rc<RefCell<State>>);
    impl Mock {
        fn call(&self, n: u8) {
            let mut s = self.0.borrow_mut();
            s.calls.push(n);
            if s.reset_at == Some(s.calls.len()) {
                s.generation += 1;
            }
        }
    }
    impl WordBus for Mock {
        fn begin(&mut self) -> Result<(), BusError> {
            self.call(1);
            Ok(())
        }
        fn word(&mut self, _: u16) -> Result<u16, BusError> {
            self.call(2);
            Ok(0)
        }
        fn end(&mut self) -> Result<(), BusError> {
            self.call(3);
            Ok(())
        }
    }
    impl EpochWordBus for Mock {
        fn generation(&self) -> u64 {
            self.0.borrow().generation
        }
    }
    #[test]
    fn every_selected_boundary_releases_once() {
        for reset_at in 1..=6 {
            let s = Rc::new(RefCell::new(State {
                reset_at: Some(reset_at),
                ..Default::default()
            }));
            let mut u = SerializedUio::new(EpochGuard::new(Mock(s.clone())));
            assert!(matches!(
                u.exchange(&[0xf6a1, 0, 0, 0x5aa5], &mut [0; 4]),
                Err(BusError::Reset | BusError::Broken)
            ));
            assert_eq!(s.borrow().calls.iter().filter(|&&c| c == 1).count(), 1);
            assert_eq!(s.borrow().calls.iter().filter(|&&c| c == 3).count(), 1);
            let count = s.borrow().calls.len();
            assert_eq!(u.exchange(&[0xf6a0, 0], &mut [0; 2]), Err(BusError::Broken));
            assert_eq!(s.borrow().calls.len(), count);
        }
    }
    #[test]
    fn stale_guard_never_acquires() {
        let s = Rc::new(RefCell::new(State::default()));
        let mut u = SerializedUio::new(EpochGuard::new(Mock(s.clone())));
        s.borrow_mut().generation = 1;
        assert_eq!(u.exchange(&[0xf6a0, 0], &mut [0; 2]), Err(BusError::Reset));
        assert!(s.borrow().calls.is_empty());
    }
    #[test]
    fn unchanged_epoch_success() {
        let s = Rc::new(RefCell::new(State::default()));
        let mut u = SerializedUio::new(EpochGuard::new(Mock(s.clone())));
        assert_eq!(u.exchange(&[0xf6a0, 0], &mut [0; 2]), Ok(()));
        assert_eq!(s.borrow().calls, [1, 2, 2, 3]);
    }
}
