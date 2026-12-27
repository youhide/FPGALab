//! V3 fixed-envelope local owner IPC. No hardware mapping or background I/O.
use rust_mailbox_driver::BusError;
use rust_mister_port::WordTransaction;
use std::{
    io::{Read, Write},
    os::unix::net::UnixStream,
    time::Duration,
};
const SIZE: usize = 28;
pub struct Client {
    stream: UnixStream,
    epoch: u64,
    next: u32,
    poisoned: bool,
}
impl Client {
    pub fn attach(stream: UnixStream) -> Result<Self, BusError> {
        stream
            .set_read_timeout(Some(Duration::from_secs(2)))
            .map_err(|_| BusError::Broken)?;
        stream
            .set_write_timeout(Some(Duration::from_secs(2)))
            .map_err(|_| BusError::Broken)?;
        let mut client = Self {
            stream,
            epoch: 0,
            next: 1,
            poisoned: false,
        };
        client.transaction(&[], &mut [], true)?;
        Ok(client)
    }
    fn transaction(
        &mut self,
        words: &[u16],
        replies: &mut [u16],
        hello: bool,
    ) -> Result<(), BusError> {
        if self.poisoned {
            return Err(BusError::Broken);
        }
        if words.len() != replies.len() || words.len() > 4 || self.next == u32::MAX {
            return Err(BusError::Rejected);
        }
        let mut req = [0; SIZE];
        req[..4].copy_from_slice(b"FL62");
        req[4..8].copy_from_slice(&self.next.to_be_bytes());
        req[8..16].copy_from_slice(&self.epoch.to_be_bytes());
        req[16] = words.len() as u8;
        for (i, w) in words.iter().enumerate() {
            req[20 + 2 * i..22 + 2 * i].copy_from_slice(&w.to_be_bytes());
        }
        let mut r = [0; SIZE];
        if self
            .stream
            .write_all(&req)
            .and_then(|_| self.stream.read_exact(&mut r))
            .is_err()
        {
            // Unknown completion across IPC loss must never be retried.
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        if &r[..4] != b"FR62"
            || u32::from_be_bytes(r[4..8].try_into().unwrap()) != self.next
            || r[18] != 0
            || r[19] != 0
        {
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        let generation = u64::from_be_bytes(r[8..16].try_into().unwrap());
        self.next += 1;
        if r[16] != 0 {
            self.poisoned = true;
            if r[17] != 0 || r[20..].iter().any(|&v| v != 0) {
                return Err(BusError::Broken);
            }
            return Err(match r[16] {
                1 => BusError::Rejected,
                2 => BusError::Reset,
                _ => BusError::Broken,
            });
        }
        if r[17] as usize != words.len()
            || (!hello && generation != self.epoch)
            || r[20 + 2 * words.len()..].iter().any(|&v| v != 0)
        {
            self.poisoned = true;
            return Err(BusError::Broken);
        }
        self.epoch = generation;
        for (i, v) in replies.iter_mut().enumerate() {
            *v = u16::from_be_bytes(r[20 + 2 * i..22 + 2 * i].try_into().unwrap());
        }
        Ok(())
    }
}
impl WordTransaction for Client {
    fn exchange(&mut self, words: &[u16], replies: &mut [u16]) -> Result<(), BusError> {
        if !matches!(
            words,
            [0xf6a0, 0]
                | [0xf6a1, _, _, 0x5aa5]
                | [0xf6a2, 0, 0, 0x5aa5]
                | [0xf6a3, 0, 0, 0x5aa5]
                | [0xf6a4, _, _, 0x5aa5]
        ) {
            return Err(BusError::Rejected);
        }
        self.transaction(words, replies, false)
    }
}
