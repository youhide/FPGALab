use paced_mailbox::{PacedBus, WaitProgress};
use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Bus, BusError, Command, Driver};
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio};
use transaction_trailer::MisterPort;
use transaction_trailer::{SerializedUio, WordBus};
struct Sim {
    child: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
    words: usize,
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
            Ok(())
        } else {
            Err(BusError::Broken)
        }
    }
}
struct Adapter {
    bus: GpBus<MisterPort<SerializedUio<Sim>>>,
}
impl Bus for Adapter {
    fn read(&mut self, w: u8) -> Result<u32, BusError> {
        self.bus.read(w)
    }
    fn write(&mut self, w: u8, v: u32) -> Result<(), BusError> {
        self.bus.write(w, v)
    }
}
impl WaitProgress for Adapter {
    fn wait_us(&mut self, n: u32) -> Result<(), BusError> {
        self.bus.port_mut().io_mut().io_mut().idle(n)
    }
}
fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let p = MisterPort::attach(SerializedUio::new(Sim::spawn(&image))).unwrap();
    let b = GpBus::connect(p, 128).unwrap();
    let mut host =
        Driver::connect(PacedBus::new(Adapter { bus: b }, 2, 128).unwrap(), 20000).unwrap();
    for (a, b) in [(0, 0), (0, 0), (3, 0), (0, 0)] {
        assert_eq!(
            host.execute(Command::Step { p1: a, p2: b }).unwrap().code,
            0
        );
    }
    for (frame, player, buttons) in [(0, 0, 1), (1, 1, 2), (2, 1, 1)] {
        assert_eq!(
            host.execute(Command::Correct {
                frame,
                player,
                buttons
            })
            .unwrap()
            .code,
            0
        );
    }
    for frame in 0..4 {
        let c = host.execute(Command::Confirm { frame }).unwrap();
        assert_eq!(c.code, 0);
        assert_eq!(c.confirmed_next, frame + 1);
    }
    let c = host.execute(Command::Render).unwrap();
    assert_eq!(c.code, 0);
    assert_eq!(c.registers, [4, 17, 4, 15, 0, 0xdaa66d2c, 34, 0]);
    let bus = &mut host.transport_mut().inner_mut().bus;
    let retries = bus.retries();
    let counts = bus.port_mut().io_mut().io_mut().finish();
    assert!(retries > 0);
    println!("PASS: 12 commands, exact corrected checkpoint, {} exclusive UIO sessions, {} reads, {} writes, {} uncertain word receipts recovered; every acquired session released",counts[0],counts[1],counts[2],retries);
}
