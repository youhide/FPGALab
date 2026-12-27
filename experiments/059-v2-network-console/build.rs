// Inherit authenticated gameplay and progress-based liveness; only the
// simulation transport changes to the actual hps_io v2 interface.
mod prior {
    include!("../055-progress-liveness/build.rs");
    pub fn generate() {
        main();
    }
}
fn main() {
    prior::generate();
    let path = std::path::PathBuf::from(std::env::var_os("OUT_DIR").unwrap()).join("harness.rs");
    let source = std::fs::read_to_string(&path).unwrap();
    // The scaled video/paced audio simulation has a higher wall cost.
    // Keep the exact same frame/rollback checks; extend only the host
    // fixture's wall-clock safety limits.
    assert_eq!(source.matches("Duration::from_secs(75)").count(), 1);
    assert_eq!(source.matches("Duration::from_secs(3)").count(), 1);
    std::fs::write(
        path,
        source
            .replace("Duration::from_secs(75)", "Duration::from_secs(300)")
            .replace("Duration::from_secs(3)", "Duration::from_secs(45)")
            .replace("host.execute(command).expect(\"mailbox command\")", "host.execute(command).unwrap_or_else(|error| panic!(\"mailbox command {command:?}: {error:?}\"))"),
    )
    .unwrap();
}
