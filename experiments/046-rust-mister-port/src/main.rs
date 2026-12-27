use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Command, Driver};
use rust_mister_port::MisterPort;
mod sim;
use sim::SimWords;
fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let port = MisterPort::attach(SimWords::spawn(&image)).unwrap();
    let bus = GpBus::connect(port, 128).unwrap();
    let mut driver = Driver::connect(bus, 20000).unwrap();
    for (a, b) in [(0, 0), (0, 0), (3, 0), (0, 0)] {
        let c = driver.execute(Command::Step { p1: a, p2: b }).unwrap();
        assert_eq!(c.code, 0);
    }
    for (frame, player, buttons) in [(0, 0, 1), (1, 1, 2), (2, 1, 1)] {
        let c = driver
            .execute(Command::Correct {
                frame,
                player,
                buttons,
            })
            .unwrap();
        assert_eq!(c.code, 0);
    }
    for frame in 0..4 {
        let c = driver.execute(Command::Confirm { frame }).unwrap();
        assert_eq!(c.code, 0);
        assert_eq!(c.confirmed_next, frame + 1);
    }
    let c = driver.execute(Command::Render).unwrap();
    assert_eq!(c.code, 0);
    assert_eq!(c.registers, [4, 17, 4, 15, 0, 0xdaa66d2c, 34, 0]);
    let b = driver.transport_mut();
    let retries = b.retries();
    let counts = b.port_mut().io_mut().finish();
    assert!(retries > 0);
    assert!(counts[0] > 2 * (counts[1] + counts[2]));
    println!("PASS: Rust extension host drove 12 real mailbox commands; exact corrected register snapshot, {} UIO frames, {} bus reads, {} writes, {} uncertain extension receipts recovered",counts[0],counts[1],counts[2],retries);
}
