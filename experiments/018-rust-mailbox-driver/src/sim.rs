//! Test-only adapter for the line-oriented Icarus Verilog mailbox bridge.
use rust_mailbox_driver::{Bus, BusError};
use std::{
    collections::HashSet,
    env,
    io::{BufRead, BufReader, BufWriter, Write},
    process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio},
};

pub struct SimBus {
    process: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
}

impl SimBus {
    pub fn spawn(image: &str) -> Self {
        let mut command = Process::new(env::var("VVP").unwrap_or_else(|_| "vvp".into()));
        if let Ok(flags) = env::var("VVP_FLAGS") {
            command.args(flags.split_whitespace());
        }
        let mut process = command
            .arg(image)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .expect("start RTL simulation");
        let mut this = Self {
            input: BufWriter::new(process.stdin.take().unwrap()),
            output: BufReader::new(process.stdout.take().unwrap()),
            process,
        };
        assert_eq!(this.line().unwrap(), "READY");
        this
    }
    fn line(&mut self) -> Result<String, BusError> {
        let mut text = String::new();
        if self
            .output
            .read_line(&mut text)
            .map_err(|_| BusError::Broken)?
            == 0
            || text.starts_with("FATAL")
        {
            return Err(BusError::Broken);
        }
        Ok(text.trim().to_string())
    }
    fn ask(&mut self, query: &str) -> Result<String, BusError> {
        writeln!(self.input, "{query}").map_err(|_| BusError::Broken)?;
        self.input.flush().map_err(|_| BusError::Broken)?;
        self.line()
    }
    fn numeric(&mut self, query: &str) -> Result<u32, BusError> {
        let out = self.ask(query)?;
        if out == "ERR" {
            return Err(BusError::Rejected);
        }
        let hex = out.strip_prefix("OK ").ok_or(BusError::Broken)?;
        u32::from_str_radix(hex, 16).map_err(|_| BusError::Broken)
    }
    pub fn ram(&mut self) -> Vec<u32> {
        let reply = self.ask("D").unwrap();
        reply
            .strip_prefix("RAM ")
            .unwrap()
            .split_whitespace()
            .map(|w| u32::from_str_radix(w, 16).unwrap())
            .collect()
    }
    pub fn capture(&mut self, frame: u32) -> (Vec<u8>, Vec<(u32, u8, u8, i32)>) {
        let reply = self.ask(&format!("V {frame}")).unwrap();
        let p = reply
            .strip_prefix(&format!("RASTER {frame} "))
            .unwrap()
            .bytes()
            .map(|c| c - b'0')
            .collect();
        let pcm = self.line().unwrap();
        let mut words = pcm.split_whitespace();
        assert_eq!(words.next(), Some("PCM"));
        let count: usize = words.next().unwrap().parse().unwrap();
        let values: Vec<_> = words
            .map(|w| {
                let mut fields = w.split(',');
                let value = (
                    fields.next().unwrap().parse().unwrap(),
                    fields.next().unwrap().parse().unwrap(),
                    fields.next().unwrap().parse().unwrap(),
                    fields.next().unwrap().parse().unwrap(),
                );
                assert!(fields.next().is_none());
                value
            })
            .collect();
        assert_eq!(count, values.len());
        (p, values)
    }
    pub fn finish(&mut self) -> (u32, u32, u32) {
        let reply = self.ask("Q").unwrap();
        let mut parts = reply.split_whitespace();
        assert_eq!(parts.next(), Some("BYE"));
        let stats = (
            parts.next().unwrap().parse().unwrap(),
            parts.next().unwrap().parse().unwrap(),
            parts.next().unwrap().parse().unwrap(),
        );
        assert!(self.process.wait().unwrap().success());
        stats
    }
}
impl Drop for SimBus {
    fn drop(&mut self) {
        if self.process.try_wait().ok().flatten().is_none() {
            let _ = self.process.kill();
            let _ = self.process.wait();
        }
    }
}
impl Bus for SimBus {
    fn read(&mut self, word: u8) -> Result<u32, BusError> {
        self.numeric(&format!("R {word}"))
    }
    fn write(&mut self, word: u8, value: u32) -> Result<(), BusError> {
        self.numeric(&format!("W {word} {value:08x}")).map(|_| ())
    }
}

/// Faults at the bus abstraction boundary: deliberately withhold the receipt
/// after the real RTL accepted an operation, or skip the request before it reaches RTL.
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
            inner: SimBus::spawn(image),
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
