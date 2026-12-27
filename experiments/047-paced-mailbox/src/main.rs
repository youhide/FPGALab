use paced_mailbox::{PacedBus, WaitProgress};
use rust_gp_driver::GpBus;
use rust_mailbox_driver::{Bus, BusError, Command, Driver};
use rust_mister_port::MisterPort;
#[path = "../../046-rust-mister-port/src/sim.rs"]
mod sim;
use sim::SimWords;
struct Adapter {
    bus: GpBus<MisterPort<SimWords>>,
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
        self.bus.port_mut().io_mut().wait_us(n)
    }
}
fn main() {
    let image = std::env::args().nth(1).expect("RTL image");
    let port = MisterPort::attach(SimWords::spawn(&image)).unwrap();
    let bus = GpBus::connect(port, 128).unwrap();
    let paced = PacedBus::new(Adapter { bus }, 2, 128).unwrap();
    let mut driver = Driver::connect(paced, 20000).unwrap();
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
    let paced = driver.transport_mut();
    let (waits, us) = paced.wait_stats();
    let b = &mut paced.inner_mut().bus;
    let retries = b.retries();
    let counts = b.port_mut().io_mut().finish();
    assert!(retries > 0 && waits > 0);
    println!("PASS: paced Rust extension drove 12 commands with exact state; {} UIO frames, {} reads, {} writes, {} retries, {} waits totaling {} nominal microseconds",counts[0],counts[1],counts[2],retries,waits,us);
}
