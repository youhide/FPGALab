mod client;
use client::Client;
use core_epoch::MisterPort;
use rust_gp_driver::GpBus;
use rust_mailbox_driver::{BusError, Command, Driver};
use std::{os::fd::FromRawFd, os::unix::net::UnixStream};
fn main() {
    let expect_reset = std::env::args().next().unwrap().ends_with("reset-guest");
    let fd: i32 = std::env::args().nth(1).unwrap().parse().unwrap();
    assert_eq!(fd, 3);
    let stream = unsafe { UnixStream::from_raw_fd(fd) };
    let port = MisterPort::attach(Client::attach(stream).unwrap()).unwrap();
    let epoch = port.epoch();
    let bus = GpBus::connect(port, 128);
    if expect_reset {
        assert!(matches!(bus, Err(BusError::Broken | BusError::Reset)));
        println!("PASS: private guest epoch {epoch} refused after unreported core reset");
        return;
    }
    let mut host = Driver::connect(bus.unwrap(), 10000).unwrap();
    let c = host.execute(Command::Step { p1: 0, p2: 0 }).unwrap();
    assert_eq!(c.sequence, 0);
    assert_eq!(c.registers[0], 1);
    assert_eq!(c.code, 0);
    println!("PASS: fresh private guest epoch {epoch} executed real sequence-zero STEP");
}
