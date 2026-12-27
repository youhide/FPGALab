// Actual version-2 simulation transport.
#[path = "../../055-progress-liveness/src/progress.rs"]
mod progress;
mod sim;
#[path = "../../054-bootstrap-console/src/wire.rs"]
mod wire;
mod harness {
    include!(concat!(env!("OUT_DIR"), "/harness.rs"));
}
fn main() {
    let scenario = match std::env::args().nth(2).as_deref() {
        None | Some("normal") => harness::Scenario::Normal,
        Some("recovery") => harness::Scenario::Recovery,
        Some("abort") => harness::Scenario::Abort,
        Some(_) => panic!("scenario must be normal, recovery or abort"),
    };
    harness::run(scenario);
}
