use owner_epoch::{EpochGuard, EpochWordBus};
use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Bus, BusError};
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio};
use std::{cell::RefCell, rc::Rc};
use transaction_trailer::{MisterPort, SerializedUio, WordBus};
struct Sim {
    child: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
    words: usize,
    generation: u64,
    selected: bool,
    begins: usize,
    ends: usize,
}
impl Sim {
    fn spawn(image: &str) -> Self {
        let mut p = Process::new(std::env::var("VVP").unwrap_or_else(|_| "vvp".into()));
        if let Ok(v) = std::env::var("VVP_FLAGS") {
            p.args(v.split_whitespace());
        }
        let mut child = p
            .arg(image)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut s = Self {
            input: BufWriter::new(child.stdin.take().unwrap()),
            output: BufReader::new(child.stdout.take().unwrap()),
            child,
            words: 0,
            generation: 0,
            selected: false,
            begins: 0,
            ends: 0,
        };
        assert_eq!(s.line().unwrap(), "READY");
        s
    }
    fn line(&mut self) -> Result<String, BusError> {
        let mut l = String::new();
        if self
            .output
            .read_line(&mut l)
            .map_err(|_| BusError::Broken)?
            == 0
            || l.starts_with("FATAL")
        {
            eprintln!("simulator reply failure: {l}");
            return Err(BusError::Broken);
        }
        Ok(l.trim().into())
    }
    fn ask(&mut self, s: &str) -> Result<String, BusError> {
        writeln!(self.input, "{s}").map_err(|_| BusError::Broken)?;
        self.input.flush().map_err(|_| BusError::Broken)?;
        self.line()
    }
    #[allow(dead_code)]
    fn idle(&mut self, us: u32) -> Result<(), BusError> {
        if self.ask(&format!("I {}", us * 50))? == "OK" {
            Ok(())
        } else {
            Err(BusError::Broken)
        }
    }
    fn finish(&mut self) -> [usize; 3] {
        let r = self.ask("Q").unwrap();
        assert!(self.child.wait().unwrap().success());
        r.strip_prefix("BYE ")
            .unwrap()
            .split_whitespace()
            .map(|v| v.parse().unwrap())
            .collect::<Vec<_>>()
            .try_into()
            .unwrap()
    }
}
impl Drop for Sim {
    fn drop(&mut self) {
        if self.child.try_wait().ok().flatten().is_none() {
            let _ = self.child.kill();
            let _ = self.child.wait();
        }
    }
}
impl WordBus for Sim {
    fn begin(&mut self) -> Result<(), BusError> {
        if self.ask("B")? == "OK" {
            assert!(!self.selected);
            self.selected = true;
            self.begins += 1;
            Ok(())
        } else {
            Err(BusError::Broken)
        }
    }
    fn word(&mut self, value: u16) -> Result<u16, BusError> {
        let r = self.ask(&format!("W {value:04x}"))?;
        self.words += 1;
        if self.words % 79 == 0 {
            return Err(BusError::Uncertain);
        }
        u16::from_str_radix(r.strip_prefix("OK ").ok_or(BusError::Broken)?, 16)
            .map_err(|_| BusError::Broken)
    }
    fn end(&mut self) -> Result<(), BusError> {
        if self.ask("E")? == "OK" {
            assert!(self.selected);
            self.selected = false;
            self.ends += 1;
            Ok(())
        } else {
            Err(BusError::Broken)
        }
    }
}

#[derive(Clone)]
struct Shared(Rc<RefCell<Sim>>);
impl WordBus for Shared {
    fn begin(&mut self) -> Result<(), BusError> {
        self.0.borrow_mut().begin()
    }
    fn word(&mut self, w: u16) -> Result<u16, BusError> {
        self.0.borrow_mut().word(w)
    }
    fn end(&mut self) -> Result<(), BusError> {
        self.0.borrow_mut().end()
    }
}
impl EpochWordBus for Shared {
    fn generation(&self) -> u64 {
        self.0.borrow().generation
    }
}

struct RawSimBus {
    bus: GpBus<MisterPort<SerializedUio<EpochGuard<Shared>>>>,
    owner: Shared,
}
impl RawSimBus {
    fn new(image: &str) -> Self {
        let owner = Shared(Rc::new(RefCell::new(Sim::spawn(image))));
        let p = MisterPort::attach(SerializedUio::new(EpochGuard::new(owner.clone()))).unwrap();
        let bus = GpBus::connect(p, 128).unwrap();
        Self { bus, owner }
    }
    pub fn ram(&mut self) -> Vec<u32> {
        let reply = self.owner.0.borrow_mut().ask("D").unwrap();
        reply
            .strip_prefix("RAM ")
            .unwrap()
            .split_whitespace()
            .map(|w| u32::from_str_radix(w, 16).unwrap())
            .collect()
    }
    pub fn capture(&mut self, frame: u32) -> (Vec<u8>, Vec<(u32, u8, u8, i32)>) {
        let mut owner = self.owner.0.borrow_mut();
        let reply = owner.ask(&format!("V {frame}")).unwrap();
        let raster = reply
            .strip_prefix(&format!("RASTER {frame} "))
            .unwrap()
            .bytes()
            .map(|c| c - b'0')
            .collect();
        let pcm = owner.line().unwrap();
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
        let mut owner = self.owner.0.borrow_mut();
        assert_eq!(owner.begins, owner.ends);
        let [sessions, reads, writes] = owner.finish();
        assert_eq!(sessions, owner.begins);
        assert!(retries > 0);
        eprintln!("V2 HPS RTL: {sessions} exclusive sessions, {reads} reads, {writes} writes, {retries} uncertain word receipts recovered");
        (reads as u32, writes as u32, 0)
    }
}
impl Bus for RawSimBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.bus.read(word)
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.bus.write(word, value)
    }
}
impl paced_mailbox::WaitProgress for RawSimBus {
    fn wait_us(&mut self, us: u32) -> Result<(), BusError> {
        self.owner.0.borrow_mut().idle(us)
    }
}
#[cfg(not(feature = "unpaced"))]
pub struct SimBus(paced_mailbox::PacedBus<RawSimBus>);
#[cfg(not(feature = "unpaced"))]
impl SimBus {
    fn new(image: &str) -> Self {
        Self(paced_mailbox::PacedBus::new(RawSimBus::new(image), 2, 128).unwrap())
    }
    pub fn ram(&mut self) -> Vec<u32> {
        self.0.inner_mut().ram()
    }
    pub fn capture(&mut self, frame: u32) -> (Vec<u8>, Vec<(u32, u8, u8, i32)>) {
        self.0.inner_mut().capture(frame)
    }
    pub fn finish(&mut self) -> (u32, u32, u32) {
        let (waits, us) = self.0.wait_stats();
        eprintln!("PACED: {waits} waits, {us} nominal microseconds");
        self.0.inner_mut().finish()
    }
}
#[cfg(not(feature = "unpaced"))]
impl Bus for SimBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.0.read(word)
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.0.write(word, value)
    }
}
#[cfg(feature = "unpaced")]
pub struct SimBus(RawSimBus);
#[cfg(feature = "unpaced")]
impl SimBus {
    fn new(image: &str) -> Self {
        Self(RawSimBus::new(image))
    }
    pub fn ram(&mut self) -> Vec<u32> {
        self.0.ram()
    }
    pub fn capture(&mut self, frame: u32) -> (Vec<u8>, Vec<(u32, u8, u8, i32)>) {
        self.0.capture(frame)
    }
    pub fn finish(&mut self) -> (u32, u32, u32) {
        self.0.finish()
    }
}
#[cfg(feature = "unpaced")]
impl Bus for SimBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.0.read(word)
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.0.write(word, value)
    }
}
use std::collections::HashSet;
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
