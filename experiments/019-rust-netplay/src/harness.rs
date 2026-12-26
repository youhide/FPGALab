use rust_mailbox_driver::{Command, Completion, Driver};
use rust_netplay::{Packet, PeerWindow, Receipt, SIZE, WINDOW};
use std::{
    cmp::Reverse,
    collections::BinaryHeap,
    env,
    net::{SocketAddr, UdpSocket},
    sync::{
        atomic::{AtomicBool, Ordering},
        Arc,
    },
    thread,
    time::{Duration, Instant},
};
#[path = "../../018-rust-mailbox-driver/src/reference.rs"]
mod reference;
#[path = "../../018-rust-mailbox-driver/src/sim.rs"]
mod sim;
use reference::Cpu;
use sim::FaultBus;

const FRAMES: u32 = 24;
const SESSION: u32 = 1901;
const DEADLINE: Duration = Duration::from_secs(75);
const SEND_PERIOD: Duration = Duration::from_millis(8);
const BLACKOUT: Duration = Duration::from_millis(1500);
const IDLE_TIMEOUT: Duration = Duration::from_secs(3);
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Scenario {
    Normal,
    Recovery,
    Abort,
}

#[derive(Default)]
struct PeerStats {
    sent: u32,
    received: u32,
    duplicates: u32,
    unexpected: u32,
    corrections: u32,
    replayed: u32,
    predictions: u32,
    stalls: u32,
    peak_speculation: u32,
    peak_unacked: usize,
    commands: u32,
}
struct Observation {
    frame: u32,
    registers: [u32; 8],
    ram: Vec<u32>,
    raster: Vec<u8>,
    pcm: Vec<(u32, u8, u8, i32)>,
    wall_ms: u128,
}
struct Report {
    stats: PeerStats,
    observations: Vec<Observation>,
    mmio_retries: u32,
    lost_receipts: u32,
    skipped: u32,
    bus_reads: u32,
    bus_writes: u32,
    head: u32,
    confirmed: u32,
    peer_ack: u32,
    aborted_at: Option<u128>,
    stall_times: Vec<u128>,
    step_times: Vec<(u128, u32)>,
}
fn own_input(ident: u8, frame: u32) -> u8 {
    let mut n = (0x19e4a9cbu32.wrapping_mul(u32::from(ident) + 1))
        .wrapping_add(frame.wrapping_mul(0x9e3779b9));
    n ^= n << 13;
    n ^= n >> 17;
    n ^= n << 5;
    (n & 3) as u8
}
fn issue(host: &mut Driver<FaultBus>, stats: &mut PeerStats, command: Command) -> Completion {
    let result = host.execute(command).expect("mailbox command");
    assert_eq!(result.sequence, stats.commands);
    assert_eq!(result.code, 0);
    stats.commands += 1;
    result
}
fn send(socket: &UdpSocket, relay: SocketAddr, window: &PeerWindow, stats: &mut PeerStats) {
    for packet in window.packets() {
        assert_eq!(socket.send_to(&packet.encode(), relay).unwrap(), SIZE);
        stats.sent += 1;
    }
    stats.peak_unacked = stats.peak_unacked.max(window.unacked());
}

fn run_peer(
    ident: u8,
    socket: UdpSocket,
    relay: SocketAddr,
    image: String,
    epoch: Instant,
    stop: Arc<AtomicBool>,
    done: Arc<AtomicBool>,
    scenario: Scenario,
) -> Report {
    let mut host = Driver::connect(FaultBus::new(&image), 10000).unwrap();
    let mut stats = PeerStats::default();
    let mut window = PeerWindow::new(ident, SESSION, FRAMES);
    let mut observations = Vec::new();
    let mut last_capture = 0;
    let period = Duration::from_millis(if ident == 0 { 3 } else { 17 });
    let mut next_step = Instant::now();
    let mut next_send = Instant::now();
    let mut last_receive = Instant::now();
    let mut aborted_at = None;
    let mut stall_times = Vec::new();
    let mut step_times = Vec::new();
    socket.set_nonblocking(true).unwrap();
    while !stop.load(Ordering::Acquire) {
        assert!(epoch.elapsed() < DEADLINE, "peer deadline exhausted");
        if aborted_at.is_some() {
            thread::sleep(Duration::from_millis(1));
            continue;
        }
        loop {
            let mut data = [0u8; 128];
            match socket.recv_from(&mut data) {
                Ok((len, source)) => {
                    if source != relay {
                        stats.unexpected += 1;
                        continue;
                    }
                    let Some(packet) = Packet::decode(&data[..len]) else {
                        stats.unexpected += 1;
                        continue;
                    };
                    let receipt = window.receive(packet);
                    if matches!(
                        receipt,
                        Receipt::New { .. }
                            | Receipt::Duplicate
                            | Receipt::AckOnly
                            | Receipt::StaleOrFuture
                    ) {
                        last_receive = Instant::now();
                    }
                    match receipt {
                        Receipt::New { correction } => {
                            stats.received += 1;
                            if let Some((f, value)) = correction {
                                issue(
                                    &mut host,
                                    &mut stats,
                                    Command::Correct {
                                        frame: f,
                                        player: 1 - ident,
                                        buttons: value,
                                    },
                                );
                                stats.corrections += 1;
                                stats.replayed += window.head - f;
                            }
                        }
                        Receipt::Duplicate => stats.duplicates += 1,
                        Receipt::AckOnly => {}
                        Receipt::StaleOrFuture | Receipt::Invalid | Receipt::Conflict => {
                            stats.unexpected += 1
                        }
                    }
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => break,
                Err(e) => panic!("UDP receive: {e}"),
            }
        }
        if scenario != Scenario::Normal
            && !window.finished()
            && last_receive.elapsed() >= IDLE_TIMEOUT
        {
            aborted_at = Some(epoch.elapsed().as_millis());
            done.store(true, Ordering::Release);
            continue;
        }
        while let Some(f) = window.next_confirmable() {
            let result = issue(&mut host, &mut stats, Command::Confirm { frame: f });
            assert_eq!(result.confirmed_next, f + 1);
            window.mark_confirmed(f);
        }
        let mut boundary = window.head > last_capture && window.head % WINDOW == 0;
        if boundary && window.head == window.confirmed {
            let result = issue(&mut host, &mut stats, Command::Render);
            assert_eq!(result.confirmed_next, window.head);
            let ram = host.transport_mut().inner.ram();
            let (raster, pcm) = host.transport_mut().inner.capture(window.head);
            observations.push(Observation {
                frame: window.head,
                registers: result.registers,
                ram,
                raster,
                pcm,
                wall_ms: epoch.elapsed().as_millis(),
            });
            last_capture = window.head;
            boundary = false;
        }
        if window.finished() && last_capture == FRAMES {
            done.store(true, Ordering::Release);
        }
        let now = Instant::now();
        if now >= next_send {
            send(&socket, relay, &window, &mut stats);
            next_send = now + SEND_PERIOD;
        }
        if window.head < FRAMES && now >= next_step {
            if !boundary && window.can_step() {
                let own = own_input(ident, window.head);
                let (p1, p2, predicted) = window.advance(own).unwrap();
                step_times.push((epoch.elapsed().as_millis(), window.head));
                let result = issue(&mut host, &mut stats, Command::Step { p1, p2 });
                assert_eq!(result.registers[0], window.head);
                stats.predictions += u32::from(predicted);
                stats.peak_speculation = stats.peak_speculation.max(window.head - window.confirmed);
                send(&socket, relay, &window, &mut stats);
            } else {
                stats.stalls += 1;
                stall_times.push(epoch.elapsed().as_millis());
            }
            next_step = now + period;
        }
        thread::sleep(Duration::from_millis(1));
    }
    if scenario == Scenario::Abort {
        assert!(aborted_at.is_some() && window.head < FRAMES);
        assert!(
            window.head - window.confirmed <= WINDOW && window.head - window.peer_ack <= WINDOW
        );
    } else {
        assert!(window.finished() && last_capture == FRAMES);
    }
    assert!(stats.peak_speculation <= WINDOW && stats.peak_unacked <= WINDOW as usize);
    let mmio_retries = host.retries();
    let transport = host.transport_mut();
    let (bus_reads, bus_writes, errors) = transport.inner.finish();
    assert_eq!(errors, 0);
    assert_eq!(
        transport.lost_doorbell_receipts + transport.skipped_doorbells,
        stats.commands
    );
    assert_eq!(
        mmio_retries,
        transport.lost_doorbell_receipts
            + transport.skipped_doorbells
            + transport.lost_reads
            + transport.lost_staging_receipts
    );
    Report {
        stats,
        observations,
        mmio_retries,
        lost_receipts: transport.lost_doorbell_receipts,
        skipped: transport.skipped_doorbells,
        bus_reads,
        bus_writes,
        head: window.head,
        confirmed: window.confirmed,
        peer_ack: window.peer_ack,
        aborted_at,
        stall_times,
        step_times,
    }
}

#[derive(Default)]
struct RelayStats {
    ingress: u32,
    dropped: u32,
    duplicated: u32,
    delivered: u32,
    blackout_dropped: u32,
    purged: usize,
}
fn random(state: &mut u32) -> u32 {
    *state ^= *state << 13;
    *state ^= *state >> 17;
    *state ^= *state << 5;
    *state
}

pub fn run(scenario: Scenario) {
    let image = env::args().nth(1).expect("compiled RTL");
    let relay = UdpSocket::bind("127.0.0.1:0").unwrap();
    relay.set_nonblocking(true).unwrap();
    let sockets = [
        UdpSocket::bind("127.0.0.1:0").unwrap(),
        UdpSocket::bind("127.0.0.1:0").unwrap(),
    ];
    let addresses = [
        sockets[0].local_addr().unwrap(),
        sockets[1].local_addr().unwrap(),
    ];
    let epoch = Instant::now();
    let stop = Arc::new(AtomicBool::new(false));
    let done = [
        Arc::new(AtomicBool::new(false)),
        Arc::new(AtomicBool::new(false)),
    ];
    let workers: Vec<_> = sockets
        .into_iter()
        .enumerate()
        .map(|(id, socket)| {
            let stop = stop.clone();
            let done = done[id].clone();
            let image = image.clone();
            let address = relay.local_addr().unwrap();
            thread::spawn(move || {
                run_peer(
                    id as u8, socket, address, image, epoch, stop, done, scenario,
                )
            })
        })
        .collect();
    let mut queue = BinaryHeap::<Reverse<(Instant, u64, usize, [u8; SIZE])>>::new();
    let mut order = 0u64;
    let mut state = 0x19010ea9;
    let mut stats = RelayStats::default();
    let mut blackout_start: Option<Instant> = None;
    while !done.iter().all(|flag| flag.load(Ordering::Acquire)) {
        if epoch.elapsed() >= DEADLINE || workers.iter().any(|w| w.is_finished()) {
            stop.store(true, Ordering::Release);
            for w in workers {
                let _ = w.join();
            }
            panic!("peer failed or relay timed out");
        }
        loop {
            let mut data = [0u8; 128];
            match relay.recv_from(&mut data) {
                Ok((len, src)) => {
                    assert_eq!(len, SIZE);
                    let p = addresses
                        .iter()
                        .position(|a| *a == src)
                        .expect("known endpoint");
                    let payload: [u8; SIZE] = data[..SIZE].try_into().unwrap();
                    stats.ingress += 1;
                    if scenario != Scenario::Normal
                        && blackout_start.is_none()
                        && Packet::decode(&payload)
                            .is_some_and(|p| p.frame >= 8 && p.frame != rust_netplay::NO_INPUT)
                    {
                        blackout_start = Some(Instant::now());
                        stats.purged = queue.len();
                        queue.clear();
                    }
                    if blackout_start.is_some_and(|start| {
                        scenario == Scenario::Abort || start.elapsed() < BLACKOUT
                    }) {
                        stats.dropped += 1;
                        stats.blackout_dropped += 1;
                        continue;
                    }
                    if (p == 0 && epoch.elapsed() < Duration::from_millis(200))
                        || random(&mut state) % 5 == 0
                    {
                        stats.dropped += 1;
                        continue;
                    }
                    let due = Instant::now()
                        + Duration::from_millis(3 + u64::from(random(&mut state) % 32));
                    order += 1;
                    queue.push(Reverse((due, order, 1 - p, payload)));
                    if random(&mut state) % 7 == 0 {
                        order += 1;
                        queue.push(Reverse((
                            due + Duration::from_millis(11),
                            order,
                            1 - p,
                            payload,
                        )));
                        stats.duplicated += 1;
                    }
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => break,
                Err(e) => panic!("relay receive: {e}"),
            }
        }
        let now = Instant::now();
        while queue
            .peek()
            .is_some_and(|Reverse((due, _, _, _))| *due <= now)
        {
            let Reverse((_, _, target, payload)) = queue.pop().unwrap();
            assert_eq!(relay.send_to(&payload, addresses[target]).unwrap(), SIZE);
            stats.delivered += 1;
        }
        thread::sleep(Duration::from_millis(1));
    }
    stop.store(true, Ordering::Release);
    let reports: Vec<Report> = workers.into_iter().map(|w| w.join().unwrap()).collect();
    let mut oracle = Cpu::new();
    let mut expected_pcm = Vec::new();
    let mut checkpoints = 0;
    let mut ram_words = 0;
    let mut pixels = 0;
    let mut pcm_samples = 0;
    for frame in 0..FRAMES {
        oracle.frame(own_input(0, frame) | (own_input(1, frame) << 2));
        for (kind, active) in oracle.events().into_iter().enumerate() {
            if active {
                for n in 0..128u8 {
                    let a = 4096 - 32 * i32::from(n);
                    expected_pcm.push((
                        frame,
                        kind as u8,
                        n,
                        if n / (if kind == 0 { 4 } else { 8 }) % 2 == 0 {
                            a
                        } else {
                            -a
                        },
                    ));
                }
            }
        }
        if (frame + 1) % WINDOW == 0 {
            for report in &reports {
                let Some(observation) = report.observations.get((frame / WINDOW) as usize) else {
                    assert_eq!(scenario, Scenario::Abort);
                    continue;
                };
                assert_eq!(observation.frame, frame + 1);
                assert_eq!(observation.registers, oracle.registers());
                assert_eq!(observation.ram, oracle.ram);
                assert_eq!(observation.raster, oracle.raster());
                assert_eq!(observation.pcm, expected_pcm);
                checkpoints += 1;
                ram_words += observation.ram.len();
                pixels += observation.raster.len();
                pcm_samples += observation.pcm.len();
            }
            expected_pcm.clear();
        }
    }
    assert!(stats.dropped > 0 && reports.iter().map(|r| r.stats.corrections).sum::<u32>() > 0);
    assert!(reports.iter().map(|r| r.stats.stalls).sum::<u32>() > 0);
    if scenario != Scenario::Normal {
        let start = blackout_start
            .expect("outage must occur in-flight")
            .duration_since(epoch)
            .as_millis();
        let end = if scenario == Scenario::Recovery {
            start + BLACKOUT.as_millis()
        } else {
            epoch.elapsed().as_millis()
        };
        assert!(stats.blackout_dropped > 0);
        println!("OUTAGE: {:?}, start {}ms, end {}ms, {} dropped during blackout, {} queued packets purged",scenario,start,end,stats.blackout_dropped,stats.purged);
        for (id, r) in reports.iter().enumerate() {
            let stalls = r
                .stall_times
                .iter()
                .filter(|&&ms| ms >= start + 200 && ms < end)
                .count();
            assert!(stalls > 0, "peer never stalled during outage");
            // Once any previously received input is drained, neither peer can
            // step during the last 500ms of a recovering blackout.
            let late_steps = r
                .step_times
                .iter()
                .filter(|&&(ms, _)| ms >= start + 1000 && ms < end)
                .count();
            if scenario == Scenario::Recovery {
                assert_eq!(late_steps, 0, "advanced late in blackout");
            }
            if let Some(abort) = r.aborted_at {
                assert!(r.step_times.iter().all(|&(ms, _)| ms <= abort));
                println!(
                    "ABORT {id}: at {abort}ms; head {}, confirmed {}, ack {}; no later steps",
                    r.head, r.confirmed, r.peer_ack
                );
            } else {
                assert_eq!(r.head, FRAMES);
            }
            println!("OUTAGE PEER {id}: {stalls} stall ticks during blackout; {late_steps} steps after the first second of blackout; final head {}, confirmed {}, ack {}",r.head,r.confirmed,r.peer_ack);
        }
    }
    println!("PASS: {checkpoints} exact checkpoints, {ram_words} RAM words, {pixels} pixels, {pcm_samples} PCM samples");
    println!("RELAY: {} ingress, {} dropped, {} duplicate deliveries scheduled, {} delivered, {} pending",stats.ingress,stats.dropped,stats.duplicated,stats.delivered,queue.len());
    for (id, r) in reports.iter().enumerate() {
        println!("PEER {id}: {} inputs, {} predictions, {} corrections, {} replayed frames, {} stalls, {} peak speculation, {} peak unacked, {} commands, {} MMIO retries ({} after acceptance, {} skipped doorbells), {} bus reads, {} writes",r.stats.received,r.stats.predictions,r.stats.corrections,r.stats.replayed,r.stats.stalls,r.stats.peak_speculation,r.stats.peak_unacked,r.stats.commands,r.mmio_retries,r.lost_receipts,r.skipped,r.bus_reads,r.bus_writes);
        println!(
            "TRACE {id}: {:?}",
            r.observations
                .iter()
                .map(|o| (o.wall_ms, o.frame))
                .collect::<Vec<_>>()
        );
    }
    if let Ok(path) = env::var("CAPTURE_PATH") {
        let palette = [
            [11, 22, 37],
            [20, 41, 65],
            [132, 241, 255],
            [251, 183, 123],
            [240, 247, 252],
            [83, 109, 133],
        ];
        let mut bytes = b"P6\n160 120\n255\n".to_vec();
        for &p in &reports[1]
            .observations
            .last()
            .expect("confirmed capture")
            .raster
        {
            bytes.extend_from_slice(&palette[p as usize]);
        }
        std::fs::write(path, bytes).unwrap();
    }
}
