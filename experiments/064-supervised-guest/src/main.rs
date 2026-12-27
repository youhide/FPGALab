use owner_ipc::Client;
use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Command, Driver};
use std::{os::fd::FromRawFd, os::unix::net::UnixStream};
use transaction_trailer::MisterPort;
fn main() {
    // The supervisor's only argument identifies the private inherited FD.
    let fd: i32 = std::env::args().nth(1).expect("owner fd").parse().unwrap();
    assert_eq!(fd, 3);
    let stream = unsafe { UnixStream::from_raw_fd(fd) };
    let port = MisterPort::attach(Client::attach(stream).unwrap()).unwrap();
    let mut driver = Driver::connect(GpBus::connect(port, 128).unwrap(), 10000).unwrap();
    let result = driver.execute(Command::Step { p1: 0, p2: 0 }).unwrap();
    assert_eq!(result.sequence, 0);
    assert_eq!(result.registers[0], 1);
    assert_eq!(result.code, 0);
    println!("PASS: supervised Rust guest executed actual RTL sequence-zero STEP");
}
