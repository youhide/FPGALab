use owner_epoch::{EpochGuard, EpochWordBus};
use rust_gp_driver::{GpBus, Port};
use rust_mailbox_driver::{BusError, Command, Driver};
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
    fault_at: Option<usize>,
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
            fault_at: None,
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
    fn reset(&mut self) -> Result<(), BusError> {
        if self.ask("R")? != "OK" {
            return Err(BusError::Broken);
        }
        self.generation = self.generation.checked_add(1).ok_or(BusError::Broken)?;
        Ok(())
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
        if self.fault_at == Some(self.words) {
            self.fault_at = None;
            self.reset()?;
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
fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let owner = Shared(Rc::new(RefCell::new(Sim::spawn(&image))));
    let mut rejected = 0;
    for position in 1..=4 {
        let mut p = MisterPort::attach(SerializedUio::new(EpochGuard::new(owner.clone()))).unwrap();
        {
            let mut o = owner.0.borrow_mut();
            o.fault_at = Some(o.words + position);
        }
        assert!(matches!(
            p.publish(0x80000000),
            Err(BusError::Reset | BusError::Broken)
        ));
        let words = owner.0.borrow().words;
        assert_eq!(p.observe(), Err(BusError::Broken));
        assert_eq!(owner.0.borrow().words, words);
        assert!(!owner.0.borrow().selected);
        rejected += 1;
        // The same simulated owner explicitly opens a new epoch. A new
        // driver starts fresh; the earlier command is never retried.
        let p = MisterPort::attach(SerializedUio::new(EpochGuard::new(owner.clone()))).unwrap();
        let mut host = Driver::connect(GpBus::connect(p, 128).unwrap(), 20000).unwrap();
        let c = host.execute(Command::Step { p1: 0, p2: 0 }).unwrap();
        assert_eq!(c.sequence, 0);
        assert_eq!(c.registers[0], 1);
        owner.0.borrow_mut().reset().unwrap();
    }
    let mut s = owner.0.borrow_mut();
    assert_eq!(s.begins, s.ends);
    let counts = s.finish();
    assert_eq!(counts[0], s.begins);
    println!("PASS: {rejected} owner-observed mid-word resets, {rejected} old ports poisoned, {rejected} fresh sequence-zero steps, {} exclusive sessions, all released",counts[0]);
}
