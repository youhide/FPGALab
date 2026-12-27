mod sim;
mod harness {
    include!(concat!(env!("OUT_DIR"), "/harness.rs"));
}
fn main() {
    harness::run(harness::Scenario::Normal);
}
