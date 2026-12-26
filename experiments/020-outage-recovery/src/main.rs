// Reuse the live two-peer harness; change only the relay fault scenario.
#[path = "../../019-rust-netplay/src/harness.rs"]
mod harness;
fn main() {
    let scenario = match std::env::args().nth(2).as_deref() {
        Some("recovery") => harness::Scenario::Recovery,
        Some("abort") => harness::Scenario::Abort,
        _ => panic!("expected recovery or abort scenario"),
    };
    harness::run(scenario);
}
