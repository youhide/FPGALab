use rust_mailbox_driver::{Command, Driver};
use std::env;
mod reference;
mod sim;
use reference::Cpu;
use sim::FaultBus;

fn main() {
    let image = env::args().nth(1).expect("compiled RTL bridge");
    let mut host = Driver::connect(FaultBus::new(&image), 10000).expect("boot and attach");
    let mut reference = Cpu::new();
    let mut commands = 0;
    let mut corrections = 0;
    let mut register_checks = 0;
    let mut ram_words = 0;
    let mut pixels = 0;
    let mut samples_checked = 0;
    let mut expected_seq = 0;
    let mut seed = 0x7189c45bu32;
    let mut prediction = 0u8;
    let mut last_capture = Vec::new();

    fn issue(
        host: &mut Driver<FaultBus>,
        seq: &mut u32,
        count: &mut u32,
        cmd: Command,
        code: u8,
    ) -> rust_mailbox_driver::Completion {
        let result = host.execute(cmd).unwrap();
        assert_eq!(result.sequence, *seq);
        assert_eq!(result.code, code);
        *seq = seq.wrapping_add(1);
        *count += 1;
        result
    }

    for base in (0..24u32).step_by(4) {
        let mut truth = Vec::new();
        for _ in 0..4 {
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            let a = (seed & 3) as u8;
            let b = ((seed >> 7) & 3) as u8;
            truth.push((a, b));
            issue(
                &mut host,
                &mut expected_seq,
                &mut commands,
                Command::Step {
                    p1: a,
                    p2: prediction,
                },
                0,
            );
        }
        if base == 0 {
            issue(
                &mut host,
                &mut expected_seq,
                &mut commands,
                Command::Step { p1: 0, p2: 0 },
                1,
            );
            issue(
                &mut host,
                &mut expected_seq,
                &mut commands,
                Command::Render,
                4,
            );
        }
        for (i, (_, b)) in truth.iter().enumerate().rev() {
            if *b != prediction {
                issue(
                    &mut host,
                    &mut expected_seq,
                    &mut commands,
                    Command::Correct {
                        frame: base + i as u32,
                        player: 1,
                        buttons: *b,
                    },
                    0,
                );
                corrections += 1;
            }
        }
        let mut expected_pcm = Vec::new();
        for (i, (a, b)) in truth.iter().enumerate() {
            reference.frame(*a | (*b << 2));
            for (kind, active) in reference.events().iter().enumerate() {
                if *active {
                    for n in 0..128u8 {
                        let amplitude = 4096 - 32 * i32::from(n);
                        let sample = if n / (if kind == 1 { 8 } else { 4 }) % 2 == 1 {
                            -amplitude
                        } else {
                            amplitude
                        };
                        expected_pcm.push((base + i as u32, kind as u8, n, sample));
                    }
                }
            }
            issue(
                &mut host,
                &mut expected_seq,
                &mut commands,
                Command::Confirm {
                    frame: base + i as u32,
                },
                0,
            );
        }
        if base == 0 {
            issue(
                &mut host,
                &mut expected_seq,
                &mut commands,
                Command::Correct {
                    frame: 0,
                    player: 1,
                    buttons: 0,
                },
                1,
            );
        }
        let result = issue(
            &mut host,
            &mut expected_seq,
            &mut commands,
            Command::Render,
            0,
        );
        assert_eq!(result.confirmed_next, base + 4);
        assert_eq!(result.registers, reference.registers());
        register_checks += 1;
        let actual_ram = host.transport_mut().inner.ram();
        assert_eq!(actual_ram, reference.ram);
        ram_words += actual_ram.len();
        let (raster, pcm) = host.transport_mut().inner.capture(base + 4);
        assert_eq!(raster, reference.raster());
        assert_eq!(pcm, expected_pcm);
        pixels += raster.len();
        samples_checked += pcm.len();
        last_capture = raster;
        prediction = truth.last().unwrap().1;
    }
    let retries = host.retries();
    let transport = host.transport_mut();
    let (reads, writes, errors) = transport.inner.finish();
    assert_eq!(errors, 0);
    assert_eq!(
        transport.lost_doorbell_receipts + transport.skipped_doorbells,
        commands
    );
    assert_eq!(
        retries,
        transport.lost_doorbell_receipts
            + transport.skipped_doorbells
            + transport.lost_reads
            + transport.lost_staging_receipts
    );
    assert!(
        corrections > 0 && transport.skipped_doorbells > 0 && transport.lost_doorbell_receipts > 0
    );
    println!("PASS: {commands} completed sequences; {corrections} late corrections; {register_checks} exact register checkpoints; {ram_words} RAM words; {pixels} pixels; {samples_checked} PCM samples");
    println!("BUS: {reads} RTL reads, {writes} RTL writes, {errors} bus errors; {} lost doorbell receipts, {} skipped doorbells, {} lost reads, {} lost staging receipts, {retries} retried operations",transport.lost_doorbell_receipts,transport.skipped_doorbells,transport.lost_reads,transport.lost_staging_receipts);
    if let Ok(path) = env::var("CAPTURE_PATH") {
        let palette = [
            [11, 22, 37],
            [20, 41, 65],
            [132, 241, 255],
            [251, 183, 123],
            [240, 247, 252],
            [83, 109, 133],
        ];
        let mut data = b"P6\n160 120\n255\n".to_vec();
        for p in last_capture {
            data.extend_from_slice(&palette[p as usize]);
        }
        std::fs::write(path, data).unwrap();
    }
}
