use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Bus, BusError};
use std::collections::HashSet;

#[path = "../../037-rust-gp-driver/src/sim.rs"]
mod raw_port;
use raw_port::SimPort;

pub struct SimBus {
    bus: GpBus<SimPort>,
}
impl SimBus {
    fn new(image: &str) -> Self {
        Self {
            bus: GpBus::connect(SimPort::spawn(image), 128).unwrap(),
        }
    }
    pub fn ram(&mut self) -> Vec<u32> {
        let reply = self.bus.port_mut().ask("D").unwrap();
        reply
            .strip_prefix("RAM ")
            .unwrap()
            .split_whitespace()
            .map(|w| u32::from_str_radix(w, 16).unwrap())
            .collect()
    }
    pub fn capture(&mut self, frame: u32) -> (Vec<u8>, Vec<(u32, u8, u8, i32)>) {
        let reply = self.bus.port_mut().ask(&format!("V {frame}")).unwrap();
        let raster = reply
            .strip_prefix(&format!("RASTER {frame} "))
            .unwrap()
            .bytes()
            .map(|c| c - b'0')
            .collect();
        let pcm = self.bus.port_mut().line().unwrap();
        let mut words = pcm.split_whitespace();
        assert_eq!(words.next(), Some("PCM"));
        let count: usize = words.next().unwrap().parse().unwrap();
        let values: Vec<_> = words
            .map(|w| {
                let mut f = w.split(',');
                let v = (
                    f.next().unwrap().parse().unwrap(),
                    f.next().unwrap().parse().unwrap(),
                    f.next().unwrap().parse().unwrap(),
                    f.next().unwrap().parse().unwrap(),
                );
                assert!(f.next().is_none());
                v
            })
            .collect();
        assert_eq!(count, values.len());
        (raster, values)
    }
    pub fn finish(&mut self) -> (u32, u32, u32) {
        let retries = self.bus.retries();
        let [segments, reads, writes] = self.bus.port_mut().finish();
        assert_eq!(segments, 2 * (reads + writes));
        assert!(retries > 0);
        eprintln!("RAW GP RTL: {segments} acknowledged segments, {reads} reads, {writes} writes, {retries} uncertain raw port receipts recovered");
        (reads as u32, writes as u32, 0)
    }
}
impl Bus for SimBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.bus.read(word)
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.bus.write(word, value)
    }
}

// Same mailbox-level fault schedule as 018; the raw GP port adds a second
// distinct fault layer handled by the 037 codec before a bus operation returns.
pub struct FaultBus {
    pub inner: SimBus,
    calls: u32,
    seen: HashSet<u32>,
    pub lost_doorbell_receipts: u32,
    pub skipped_doorbells: u32,
    pub lost_reads: u32,
    pub lost_staging_receipts: u32,
}
impl FaultBus {
    pub fn new(image: &str) -> Self {
        Self {
            inner: SimBus::new(image),
            calls: 0,
            seen: HashSet::new(),
            lost_doorbell_receipts: 0,
            skipped_doorbells: 0,
            lost_reads: 0,
            lost_staging_receipts: 0,
        }
    }
}
impl Bus for FaultBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.calls += 1;
        let answer = self.inner.read(word)?;
        if self.calls % 47 == 0 {
            self.lost_reads += 1;
            Err(BusError::Uncertain)
        } else {
            Ok(answer)
        }
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.calls += 1;
        if word == 6 && self.seen.insert(value) {
            if value % 3 == 1 {
                self.skipped_doorbells += 1;
                return Err(BusError::Uncertain);
            }
            self.inner.write(word, value)?;
            self.lost_doorbell_receipts += 1;
            return Err(BusError::Uncertain);
        }
        self.inner.write(word, value)?;
        if (3..=5).contains(&word) && self.calls % 7 == 0 {
            self.lost_staging_receipts += 1;
            Err(BusError::Uncertain)
        } else {
            Ok(())
        }
    }
}
