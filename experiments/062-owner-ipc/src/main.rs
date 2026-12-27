use owner_ipc::Client;
use rust_gp_driver::{GpBus, Port};
use rust_mailbox_driver::{BusError, Command, Driver};
use std::{os::fd::FromRawFd, os::unix::net::UnixStream};
use transaction_trailer::MisterPort;
fn main() {
    // Only the local fixture hands us an already-connected Unix stream.
    let fd = std::env::args().nth(1).unwrap().parse().unwrap();
    let stream = unsafe { UnixStream::from_raw_fd(fd) };
    let mut port = MisterPort::attach(Client::attach(stream).unwrap()).unwrap();
    if std::env::args().nth(2).as_deref() == Some("rtl") {
        let mut driver = Driver::connect(GpBus::connect(port, 128).unwrap(), 10000).unwrap();
        let result = driver.execute(Command::Step { p1: 0, p2: 0 }).unwrap();
        assert_eq!(result.sequence, 0);
        assert_eq!(result.registers[0], 1);
        assert_eq!(result.code, 0);
        println!("PASS: Rust IPC guest issued a real RTL sequence-zero STEP");
        return;
    }
    assert_eq!(port.observe(), Ok(0x81234567));
    assert_eq!(port.publish(0x80123456), Ok(()));
    assert!(matches!(
        port.observe(),
        Err(BusError::Reset | BusError::Broken)
    ));
    assert_eq!(port.publish(0), Err(BusError::Broken));
    println!("PASS: Rust guest received exact v2 values, reset invalidated the connection");
}
