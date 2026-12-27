// Retain the exact 019 oracle, simulation pacing, fault schedules and
// assertions; change only the wire boundary and test-specific injection.
use std::{env, fs, path::PathBuf};
fn change(source: &mut String, from: &str, to: &str) {
    assert_eq!(
        source.matches(from).count(),
        1,
        "harness boundary changed: {from}"
    );
    *source = source.replacen(from, to, 1);
}
fn main() {
    let root = PathBuf::from(env::var_os("CARGO_MANIFEST_DIR").unwrap());
    let original = root.join("../019-rust-netplay/src/harness.rs");
    let reference = root
        .join("../018-rust-mailbox-driver/src/reference.rs")
        .canonicalize()
        .unwrap();
    println!("cargo:rerun-if-changed={}", original.display());
    println!("cargo:rerun-if-changed={}", reference.display());
    let mut source = fs::read_to_string(&original).unwrap();
    change(&mut source,
        "#[path = \"../../018-rust-mailbox-driver/src/reference.rs\"]\nmod reference;\n#[path = \"../../018-rust-mailbox-driver/src/sim.rs\"]\nmod sim;",
        &format!("#[path = {:?}]\nmod reference;\nuse crate::sim;\nuse crate::wire::*;", reference));
    change(
        &mut source,
        "Packet, PeerWindow, Receipt, SIZE, WINDOW",
        "Packet, PeerWindow, Receipt, WINDOW",
    );
    change(
        &mut source,
        "const SESSION: u32 = 1901;",
        "const SESSION: u32 = session_agreement::WIRE_SESSION;",
    );
    change(
        &mut source,
        "    unexpected: u32,",
        "    unexpected: u32,\n    unauthenticated: u32,",
    );
    change(
        &mut source,
        "window: &PeerWindow, stats: &mut PeerStats) {",
        "window: &PeerWindow, stats: &mut PeerStats, gate: &AuthGate) {",
    );
    change(
        &mut source,
        "socket.send_to(&packet.encode(), relay)",
        "socket.send_to(&gate.seal(packet).unwrap(), relay)",
    );
    change(
        &mut source,
        "    scenario: Scenario,\n) -> Report {",
        "    scenario: Scenario,\n    gate: AuthGate,\n) -> Report {",
    );
    change(&mut source, "let Some(packet) = Packet::decode(&data[..len]) else {\n                        stats.unexpected += 1;", "let Some(packet) = gate.unseal(&data[..len]) else {\n                        stats.unauthenticated += 1;");
    assert_eq!(
        source
            .matches("send(&socket, relay, &window, &mut stats);")
            .count(),
        2
    );
    source = source.replace(
        "send(&socket, relay, &window, &mut stats);",
        "send(&socket, relay, &window, &mut stats, &gate);",
    );
    change(&mut source, "    let epoch = Instant::now();", "    let (gates, stale) = establish(&relay, &sockets, addresses);\n    let epoch = Instant::now();");
    change(
        &mut source,
        "        .enumerate()\n        .map(|(id, socket)| {",
        "        .zip(gates)\n        .enumerate()\n        .map(|(id, (socket, gate))| {",
    );
    change(
        &mut source,
        "image, epoch, stop, done, scenario,",
        "image, epoch, stop, done, scenario, gate,",
    );
    change(
        &mut source,
        "    let mut blackout_start: Option<Instant> = None;",
        "    let mut blackout_start: Option<Instant> = None;\n    let mut injected = 0u32;\n    let mut blackout_injected = 0u32;",
    );
    change(
        &mut source,
        "Packet::decode(&payload)",
        "Packet::decode(&payload[session_agreement::DATA_LEN - rust_netplay::SIZE..session_agreement::DATA_LEN])",
    );
    change(&mut source, "                    if blackout_start.is_some_and(|start| {", "                    if stats.ingress % 5 == 0 {\n                        let mut forged = payload;\n                        forged[SIZE - 1] ^= 1;\n                        relay.send_to(&forged, addresses[1-p]).unwrap();\n                        relay.send_to(&stale[p], addresses[1-p]).unwrap();\n                        injected += 2;\n                        if blackout_start.is_some_and(|start| scenario == Scenario::Abort || start.elapsed() < BLACKOUT) { blackout_injected += 2; }\n                    }\n                    if blackout_start.is_some_and(|start| {");
    change(&mut source, "    let mut oracle = Cpu::new();", "    let rejected: u32 = reports.iter().map(|r| r.stats.unauthenticated).sum();\n    assert!(injected > 0 && rejected > 0 && rejected <= injected);\n    if scenario != Scenario::Normal { assert!(blackout_injected > 0); }\n    println!(\"AUTH: {injected} forged/stale datagrams injected, {rejected} rejected before input admission, {blackout_injected} injected during blackout\");\n    let mut oracle = Cpu::new();");
    change(&mut source, "            if let Some(abort) = r.aborted_at {", "            if let Some(abort) = r.aborted_at {\n                assert!(abort <= start + IDLE_TIMEOUT.as_millis() + 500, \"untrusted traffic extended idle timeout\");");
    fs::write(
        PathBuf::from(env::var_os("OUT_DIR").unwrap()).join("harness.rs"),
        source,
    )
    .unwrap();
}
