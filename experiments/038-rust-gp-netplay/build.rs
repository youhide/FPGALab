// Use the exact prior network scheduling/oracle harness with a different
// transport module. Fail explicitly if the known import boundary changes.
use std::{env, fs, path::PathBuf};
fn main() {
    let root = PathBuf::from(env::var_os("CARGO_MANIFEST_DIR").unwrap());
    let original = root.join("../019-rust-netplay/src/harness.rs");
    let reference = root
        .join("../018-rust-mailbox-driver/src/reference.rs")
        .canonicalize()
        .unwrap();
    println!("cargo:rerun-if-changed={}", original.display());
    println!("cargo:rerun-if-changed={}", reference.display());
    let source = fs::read_to_string(&original).unwrap();
    let prior = "#[path = \"../../018-rust-mailbox-driver/src/reference.rs\"]\nmod reference;\n#[path = \"../../018-rust-mailbox-driver/src/sim.rs\"]\nmod sim;";
    assert_eq!(
        source.matches(prior).count(),
        1,
        "network harness import boundary changed"
    );
    let replacement = format!("#[path = {:?}]\nmod reference;\nuse crate::sim;", reference);
    let generated = source.replacen(prior, &replacement, 1);
    fs::write(
        PathBuf::from(env::var_os("OUT_DIR").unwrap()).join("harness.rs"),
        generated,
    )
    .unwrap();
}
