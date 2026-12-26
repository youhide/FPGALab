//! Board-neutral driver for study 017's single-master, word-addressed mailbox.
//! A transport must report resets and must not retry requests across reset epochs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BusError {
    /// The request might have executed; its response was not obtained.
    Uncertain,
    Rejected,
    Reset,
    Broken,
}

pub trait Bus {
    fn read(&mut self, word: u8) -> Result<u32, BusError>;
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError>;
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Error {
    Bus(BusError),
    Timeout,
    BadState,
    Poisoned,
    InvalidArgument,
}

#[derive(Clone, Copy, Debug)]
pub enum Command {
    Step { p1: u8, p2: u8 },
    Correct { frame: u32, player: u8, buttons: u8 },
    Confirm { frame: u32 },
    Render,
}

impl Command {
    fn words(self) -> Result<(u32, u32, u32), Error> {
        match self {
            Self::Step { p1, p2 } if p1 < 4 && p2 < 4 => Ok((1, u32::from(p1 | (p2 << 2)), 0)),
            Self::Correct {
                frame,
                player,
                buttons,
            } if player < 2 && buttons < 4 => Ok((2, u32::from(buttons | (player << 2)), frame)),
            Self::Confirm { frame } => Ok((3, 0, frame)),
            Self::Render => Ok((4, 0, 0)),
            _ => Err(Error::InvalidArgument),
        }
    }
}

#[derive(Debug, PartialEq, Eq)]
pub struct Completion {
    pub sequence: u32,
    pub code: u8,
    pub confirmed_next: u32,
    pub registers: [u32; 8],
}

pub struct Driver<B> {
    bus: B,
    next: u32,
    max_polls: usize,
    poisoned: bool,
    retries: u32,
}

const STATUS: u8 = 0;
const EXPECTED: u8 = 1;
const COMPLETED: u8 = 2;
const OPCODE: u8 = 3;
const ARG: u8 = 4;
const FRAME: u8 = 5;
const DOORBELL: u8 = 6;
const CONFIRMED: u8 = 7;
const REG_BASE: u8 = 8;
const BUSY: u32 = 1;
const BOOT_READY: u32 = 2;
const COMPLETE_VALID: u32 = 4;
const MAX_ATTEMPTS: usize = 4;

impl<B: Bus> Driver<B> {
    /// Attach to an idle mailbox in a known transport epoch. Never adopts an unknown active command.
    pub fn connect(bus: B, max_polls: usize) -> Result<Self, Error> {
        let mut s = Self {
            bus,
            next: 0,
            max_polls,
            poisoned: false,
            retries: 0,
        };
        for _ in 0..max_polls {
            let status = s.read(STATUS)?;
            if status & BOOT_READY != 0 {
                if status & BUSY != 0 {
                    return Err(Error::BadState);
                }
                s.next = s.read(EXPECTED)?;
                return Ok(s);
            }
        }
        Err(Error::Timeout)
    }

    fn read(&mut self, word: u8) -> Result<u32, Error> {
        for attempt in 0..MAX_ATTEMPTS {
            match self.bus.read(word) {
                Ok(v) => return Ok(v),
                Err(BusError::Uncertain) if attempt + 1 < MAX_ATTEMPTS => self.retries += 1,
                Err(e) => return Err(Error::Bus(e)),
            }
        }
        unreachable!()
    }

    fn write(&mut self, word: u8, value: u32) -> Result<(), Error> {
        for attempt in 0..MAX_ATTEMPTS {
            match self.bus.write(word, value) {
                Ok(()) => return Ok(()),
                Err(BusError::Uncertain) if attempt + 1 < MAX_ATTEMPTS => self.retries += 1,
                Err(e) => return Err(Error::Bus(e)),
            }
        }
        unreachable!()
    }

    fn issue(&mut self, words: (u32, u32, u32)) -> Result<Completion, Error> {
        let (opcode, argument, frame) = words;
        let seq = self.next;
        let status = self.read(STATUS)?;
        if status & (BUSY | BOOT_READY) != BOOT_READY || self.read(EXPECTED)? != seq {
            return Err(Error::BadState);
        }
        self.write(OPCODE, opcode)?;
        self.write(ARG, argument)?;
        self.write(FRAME, frame)?;
        // A lost command response must retry the SAME doorbell, not a new sequence.
        self.write(DOORBELL, seq)?;
        for _ in 0..self.max_polls {
            let status = self.read(STATUS)?;
            if status & BOOT_READY == 0 {
                return Err(Error::Bus(BusError::Reset));
            }
            if status & BUSY != 0 {
                continue;
            }
            if status & COMPLETE_VALID == 0
                || self.read(COMPLETED)? != seq
                || self.read(EXPECTED)? != seq.wrapping_add(1)
            {
                return Err(Error::BadState);
            }
            let code = (status >> 8) as u8;
            if code > 4 {
                return Err(Error::BadState);
            }
            let confirmed_next = self.read(CONFIRMED)?;
            let mut registers = [0; 8];
            for (i, word) in registers.iter_mut().enumerate() {
                *word = self.read(REG_BASE + i as u8)?;
            }
            // Detect an unexpected state transition while collecting the snapshot.
            if self.read(STATUS)? != status
                || self.read(COMPLETED)? != seq
                || self.read(EXPECTED)? != seq.wrapping_add(1)
            {
                return Err(Error::BadState);
            }
            self.next = seq.wrapping_add(1);
            return Ok(Completion {
                sequence: seq,
                code,
                confirmed_next,
                registers,
            });
        }
        Err(Error::Timeout)
    }

    pub fn execute(&mut self, command: Command) -> Result<Completion, Error> {
        if self.poisoned {
            return Err(Error::Poisoned);
        }
        let words = command.words()?;
        let result = self.issue(words);
        // A failed or uncertain transaction can leave the mailbox active.
        // Do not issue another command until the caller deliberately reconnects.
        if result.is_err() {
            self.poisoned = true;
        }
        result
    }

    pub fn retries(&self) -> u32 {
        self.retries
    }

    pub fn transport_mut(&mut self) -> &mut B {
        &mut self.bus
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[derive(Default)]
    struct Fake {
        expected: u32,
        completed: u32,
        valid: bool,
        busy: bool,
        writes: usize,
        lost_doorbell: bool,
        executed: u32,
        reset_on_write: bool,
        stuck: bool,
    }

    impl Bus for Fake {
        fn read(&mut self, word: u8) -> Result<u32, BusError> {
            Ok(match word {
                STATUS => {
                    BOOT_READY
                        | if self.busy { BUSY } else { 0 }
                        | if self.valid { COMPLETE_VALID } else { 0 }
                }
                EXPECTED => self.expected,
                COMPLETED => self.completed,
                REG_BASE => self.executed,
                _ => 0,
            })
        }
        fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
            self.writes += 1;
            if self.reset_on_write {
                return Err(BusError::Reset);
            }
            if word == DOORBELL {
                if value == self.expected {
                    self.executed += 1;
                    if self.stuck {
                        self.busy = true;
                    } else {
                        self.expected = self.expected.wrapping_add(1);
                        self.completed = value;
                        self.valid = true;
                    }
                    if self.lost_doorbell {
                        self.lost_doorbell = false;
                        return Err(BusError::Uncertain);
                    }
                } else if !self.valid || value != self.completed {
                    return Err(BusError::Rejected);
                }
            }
            Ok(())
        }
    }

    #[test]
    fn lost_completion_retries_same_sequence_through_wrap() {
        let fake = Fake {
            expected: u32::MAX,
            lost_doorbell: true,
            ..Fake::default()
        };
        let mut driver = Driver::connect(fake, 10).unwrap();
        assert_eq!(
            driver
                .execute(Command::Step { p1: 0, p2: 0 })
                .unwrap()
                .sequence,
            u32::MAX
        );
        assert_eq!(driver.retries(), 1);
        assert_eq!(
            driver
                .execute(Command::Step { p1: 1, p2: 2 })
                .unwrap()
                .sequence,
            0
        );
        assert_eq!(driver.transport_mut().executed, 2);
    }

    #[test]
    fn timeout_poison_prevents_new_doorbells() {
        let mut driver = Driver::connect(
            Fake {
                stuck: true,
                ..Fake::default()
            },
            3,
        )
        .unwrap();
        assert_eq!(
            driver.execute(Command::Step { p1: 0, p2: 0 }),
            Err(Error::Timeout)
        );
        let writes = driver.transport_mut().writes;
        assert_eq!(driver.execute(Command::Render), Err(Error::Poisoned));
        assert_eq!(driver.transport_mut().writes, writes);
    }

    #[test]
    fn explicit_reset_poison_and_invalid_args_remain_local() {
        let mut driver = Driver::connect(Fake::default(), 3).unwrap();
        assert_eq!(
            driver.execute(Command::Step { p1: 4, p2: 0 }),
            Err(Error::InvalidArgument)
        );
        assert_eq!(driver.transport_mut().writes, 0);
        driver.transport_mut().reset_on_write = true;
        assert_eq!(
            driver.execute(Command::Render),
            Err(Error::Bus(BusError::Reset))
        );
        assert_eq!(driver.execute(Command::Render), Err(Error::Poisoned));
    }

    #[test]
    fn refuses_adoption_of_unknown_active_command() {
        assert!(matches!(
            Driver::connect(
                Fake {
                    busy: true,
                    ..Fake::default()
                },
                3
            ),
            Err(Error::BadState)
        ));
    }
}
