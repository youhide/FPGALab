// Modify only the liveness boundary of the prior authenticated gameplay
// fixture. Inject an authentic current-epoch replay in the blackout.
mod prior {
    include!("../052-authenticated-console/build.rs");
    pub fn generate() {
        main();
    }
}
use std::{env, fs, path::PathBuf};
fn change(s: &mut String, from: &str, to: &str) {
    assert_eq!(s.matches(from).count(), 1, "boundary changed: {from}");
    *s = s.replacen(from, to, 1);
}
fn main() {
    prior::generate();
    let path = PathBuf::from(env::var_os("OUT_DIR").unwrap()).join("harness.rs");
    let mut source = fs::read_to_string(&path).unwrap();
    change(
        &mut source,
        "    unauthenticated: u32,",
        "    unauthenticated: u32,\n    authenticated_without_progress: u32,",
    );
    let old = "                    let receipt = window.receive(packet);\n                    if matches!(\n                        receipt,\n                        Receipt::New { .. }\n                            | Receipt::Duplicate\n                            | Receipt::AckOnly\n                            | Receipt::StaleOrFuture\n                    ) {\n                        last_receive = Instant::now();\n                    }";
    let corrected = "                    let previous_ack = window.peer_ack;\n                    let receipt = window.receive(packet);\n                    if crate::progress::made_progress(receipt, previous_ack, window.peer_ack) {\n                        last_receive = Instant::now();\n                    } else {\n                        stats.authenticated_without_progress += 1;\n                    }";
    println!("cargo:rerun-if-env-changed=FPGALAB_NEGATIVE_REPLAY_TEST");
    if env::var_os("FPGALAB_NEGATIVE_REPLAY_TEST").is_none() {
        change(&mut source, old, corrected);
    }
    change(&mut source,"    let mut blackout_injected = 0u32;","    let mut blackout_injected = 0u32;\n    let mut saved_replay = [None; 2];\n    let mut replay_injected = 0u32;");
    change(&mut source,"                    stats.ingress += 1;", "                    stats.ingress += 1;\n                    if saved_replay[p].is_none() && Packet::decode(&payload[session_agreement::DATA_LEN - rust_netplay::SIZE..session_agreement::DATA_LEN]).is_some_and(|packet|packet.frame == 0) { saved_replay[p] = Some(payload); }");
    change(&mut source,"                        stats.blackout_dropped += 1;", "                        stats.blackout_dropped += 1;\n                        if stats.ingress % 5 == 0 {\n                            let replay = saved_replay[p].expect(\"current epoch frame zero retained\");\n                            relay.send_to(&replay, addresses[1-p]).unwrap();\n                            replay_injected += 1;\n                        }");
    // A short explicit failure bound makes the negative fixture useful:
    // continuous replay must not keep either game's liveness alive.
    change(&mut source,"        loop {\n            let mut data = [0u8; 128];\n            match relay.recv_from", "        if scenario == Scenario::Abort && blackout_start.is_some_and(|start| start.elapsed() > IDLE_TIMEOUT + Duration::from_millis(700)) {\n            stop.store(true, Ordering::Release);\n            for w in workers { let _ = w.join(); }\n            panic!(\"authenticated replay prolonged idle session\");\n        }\n        loop {\n            let mut data = [0u8; 128];\n            match relay.recv_from");
    change(&mut source,"    let mut oracle = Cpu::new();", "    if scenario != Scenario::Normal { assert!(replay_injected > 0); }\n    let no_progress: u32 = reports.iter().map(|r| r.stats.authenticated_without_progress).sum();\n    println!(\"REPLAY: {replay_injected} authentic frame-zero replays injected during blackout; {no_progress} authenticated datagrams without progress\");\n    let mut oracle = Cpu::new();");
    fs::write(path, source).unwrap();
}
