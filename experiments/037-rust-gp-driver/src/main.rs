use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Command, Driver};
mod sim;
use sim::SimPort;
fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let bus = GpBus::connect(SimPort::spawn(&image), 128).unwrap();
    let mut driver = Driver::connect(bus, 512).unwrap();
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
    let transport = driver.transport_mut();
    let retries = transport.retries();
    let counts = transport.port_mut().finish();
    assert_eq!(counts[0], 2 * (counts[1] + counts[2]));
    assert!(retries > 0);
    println!("PASS: Rust GP codec drove 12 real mailbox commands; exact corrected register snapshot, {} acknowledged segments, {} bus reads, {} bus writes, {} uncertain port retries", counts[0],counts[1],counts[2],retries);
}
