use core_epoch::{MisterPort, SerializedUio, WordBus};
use rust_gp_driver::{GpBus, Port};
use rust_mailbox_driver::{BusError, Command, Driver};
use rust_mister_port::WordTransaction;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio};
use std::{cell::RefCell, rc::Rc};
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

fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let owner = Shared(Rc::new(RefCell::new(Sim::spawn(&image))));
    let mut old = MisterPort::attach(SerializedUio::new(owner.clone())).unwrap();
    let epoch = old.epoch();
    assert_eq!(old.observe(), Ok(0));
    owner.0.borrow_mut().reset().unwrap();
    // The old host deliberately receives no reset notification from
    // the simulator owner; the circuit itself revoked authorization.
    assert_eq!(old.publish(0x80000000), Err(BusError::Broken));
    let words = owner.0.borrow().words;
    assert_eq!(old.observe(), Err(BusError::Broken));
    assert_eq!(owner.0.borrow().words, words);
    let mut raw = SerializedUio::new(owner.clone());
    let mut replies = [0; 4];
    raw.exchange(
        &[0xf6a4, epoch as u16, (epoch >> 16) as u16, 0x5aa5],
        &mut replies,
    )
    .unwrap();
    assert_eq!(replies, [0x4c41, 0, 0, 0xe003]);
    let fresh = MisterPort::attach(SerializedUio::new(owner.clone())).unwrap();
    assert_eq!(fresh.epoch(), epoch + 1);
    let mut host = Driver::connect(GpBus::connect(fresh, 128).unwrap(), 20000).unwrap();
    let result = host.execute(Command::Step { p1: 0, p2: 0 }).unwrap();
    assert_eq!(result.sequence, 0);
    assert_eq!(result.registers[0], 1);
    let mut o = owner.0.borrow_mut();
    assert_eq!(o.begins, o.ends);
    let counts = o.finish();
    println!("PASS: unknown soft reset revoked v3 authorization, stale generation {} refused, fresh generation {} ran exact sequence-zero STEP, {} sessions released",epoch,epoch+1,counts[0]);
}
