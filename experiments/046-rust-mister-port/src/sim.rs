use rust_mailbox_driver::BusError;
use rust_mister_port::WordTransaction;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio};

pub struct SimWords {
    child: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
    calls: usize,
}
impl SimWords {
    pub fn spawn(image: &str) -> Self {
        let mut command = Process::new(std::env::var("VVP").unwrap_or_else(|_| "vvp".into()));
        if let Ok(flags) = std::env::var("VVP_FLAGS") {
            command.args(flags.split_whitespace());
        }
        let mut child = command
            .arg(image)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        let mut s = Self {
            input: BufWriter::new(child.stdin.take().unwrap()),
            output: BufReader::new(child.stdout.take().unwrap()),
            child,
            calls: 0,
        };
        assert_eq!(s.line().unwrap(), "READY");
        s
    }
    pub fn line(&mut self) -> Result<String, BusError> {
        let mut line = String::new();
        if self
            .output
            .read_line(&mut line)
            .map_err(|_| BusError::Broken)?
            == 0
            || line.starts_with("FATAL")
        {
            return Err(BusError::Broken);
        }
        Ok(line.trim().into())
    }
    #[allow(dead_code)] // Reused by the separate 047 paced-bus study.
    pub fn wait_us(&mut self, microseconds: u32) -> Result<(), BusError> {
        let clocks = microseconds.checked_mul(50).ok_or(BusError::Rejected)?;
        writeln!(self.input, "I {clocks}").map_err(|_| BusError::Broken)?;
        self.input.flush().map_err(|_| BusError::Broken)?;
        if self.line()? != "OK" {
            return Err(BusError::Broken);
        }
        Ok(())
    }
    pub fn finish(&mut self) -> [usize; 3] {
        writeln!(self.input, "Q").unwrap();
        self.input.flush().unwrap();
        let response = self.line().unwrap();
        assert!(self.child.wait().unwrap().success());
        response
            .strip_prefix("BYE ")
            .unwrap()
            .split_whitespace()
            .map(|w| w.parse::<usize>().unwrap())
            .collect::<Vec<_>>()
            .try_into()
            .unwrap()
    }
}
impl WordTransaction for SimWords {
    fn exchange(&mut self, words: &[u16], replies: &mut [u16]) -> Result<(), BusError> {
        write!(self.input, "X {}", words.len()).map_err(|_| BusError::Broken)?;
        for w in words {
            write!(self.input, " {w:04x}").map_err(|_| BusError::Broken)?;
        }
        writeln!(self.input).map_err(|_| BusError::Broken)?;
        self.input.flush().map_err(|_| BusError::Broken)?;
        let response = self.line()?;
        let mut parts = response.split_whitespace();
        if parts.next() != Some("OK") {
            return Err(BusError::Broken);
        }
        for r in replies {
            *r = u16::from_str_radix(parts.next().ok_or(BusError::Broken)?, 16)
                .map_err(|_| BusError::Broken)?;
        }
        if parts.next().is_some() {
            return Err(BusError::Broken);
        }
        self.calls += 1;
        // Simulated lost receipt after the full bus frame actually ended.
        if self.calls % 17 == 0 {
            return Err(BusError::Uncertain);
        }
        Ok(())
    }
}
impl Drop for SimWords {
    fn drop(&mut self) {
        if self.child.try_wait().ok().flatten().is_none() {
            let _ = self.child.kill();
            let _ = self.child.wait();
        }
    }
}
