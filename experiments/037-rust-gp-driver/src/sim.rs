use rust_gp_driver::Port;
use rust_mailbox_driver::BusError;
use std::io::{BufRead, BufReader, BufWriter, Write};
use std::process::{Child, ChildStdin, ChildStdout, Command as Process, Stdio};

pub struct SimPort {
    child: Child,
    input: BufWriter<ChildStdin>,
    output: BufReader<ChildStdout>,
    puts: usize,
    polls: usize,
}
impl SimPort {
    pub fn spawn(image: &str) -> Self {
        let mut p = Process::new(std::env::var("VVP").unwrap_or_else(|_| "vvp".into()));
        if let Ok(flags) = std::env::var("VVP_FLAGS") {
            p.args(flags.split_whitespace());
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
            puts: 0,
            polls: 0,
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
        Ok(line.trim().to_owned())
    }
    pub fn ask(&mut self, s: &str) -> Result<String, BusError> {
        writeln!(self.input, "{s}").map_err(|_| BusError::Broken)?;
        self.input.flush().map_err(|_| BusError::Broken)?;
        self.line()
    }
    pub fn finish(&mut self) -> [usize; 3] {
        let response = self.ask("Q").unwrap();
        assert!(self.child.wait().unwrap().success());
        let counts: Vec<_> = response
            .strip_prefix("BYE ")
            .unwrap()
            .split_whitespace()
            .map(|s| s.parse::<usize>().unwrap())
            .collect();
        counts.try_into().unwrap()
    }
}
impl Port for SimPort {
    fn publish(&mut self, word: u32) -> Result<(), BusError> {
        let response = self.ask(&format!("P {word:08x}"))?;
        if response != "OK" {
            return Err(BusError::Broken);
        }
        self.puts += 1;
        // The request reached the port; the host sometimes loses its receipt.
        if self.puts % 11 == 0 {
            return Err(BusError::Uncertain);
        }
        Ok(())
    }
    fn observe(&mut self) -> Result<u32, BusError> {
        let response = self.ask("R")?;
        self.polls += 1;
        if self.polls % 13 == 0 {
            return Err(BusError::Uncertain);
        }
        u32::from_str_radix(response.strip_prefix("OK ").ok_or(BusError::Broken)?, 16)
            .map_err(|_| BusError::Broken)
    }
}

impl Drop for SimPort {
    fn drop(&mut self) {
        if self.child.try_wait().ok().flatten().is_none() {
            let _ = self.child.kill();
            let _ = self.child.wait();
        }
    }
}
