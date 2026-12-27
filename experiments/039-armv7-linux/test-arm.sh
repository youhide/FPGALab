#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-normal}"; [[ "$mode" == normal || "$mode" == outage ]] || { echo "usage: bash test-arm.sh [normal|outage]" >&2; exit 2; }
src="$PWD"; drv="$(realpath ../037-rust-gp-driver)"; net="$(realpath ../038-rust-gp-netplay)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
gnu=armv7-unknown-linux-gnueabihf
musl=armv7-unknown-linux-musleabihf
qemu="${QEMU_ARM:-qemu-arm}"
"$qemu" --version
# GNU target check matches an ARM hard-float ABI without requiring a cross linker.
cargo build --manifest-path "$drv/Cargo.toml" --locked --release --lib --target "$gnu"
cargo check --manifest-path "$net/Cargo.toml" --locked --target "$gnu"
# The official Rust musl target supports self-contained static PIE linking.
export CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABIHF_LINKER=rust-lld
export RUSTFLAGS="-C link-self-contained=yes -C target-feature=+crt-static"
cargo test --manifest-path "$drv/Cargo.toml" --locked --release --lib --target "$musl" --no-run --message-format=json > "$tmp/tests.jsonl"
test_binary="$(python3 - "$tmp/tests.jsonl" <<'PY'
import json,sys
paths=[j['executable'] for line in open(sys.argv[1]) if (j:=json.loads(line)).get('reason')=='compiler-artifact' and j.get('profile',{}).get('test') and j.get('executable')]
assert len(paths)==1
print(paths[0])
PY
)"
file "$test_binary"
timeout --kill-after=2s 30s "$qemu" -cpu cortex-a9 "$test_binary"
cargo build --manifest-path "$drv/Cargo.toml" --locked --release --target "$musl" --bin rust-gp-driver
cargo build --manifest-path "$net/Cargo.toml" --locked --release --target "$musl" --bin rust-gp-netplay
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="../030-pipelined-cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s gp_port_bridge -o "$tmp/bridge" "${sources[@]}" ../035-gp-mailbox/rtl/gp_mailbox.sv "$drv/tests/gp_port_bridge.sv"
file "$CARGO_TARGET_DIR/$musl/release/rust-gp-driver" "$CARGO_TARGET_DIR/$musl/release/rust-gp-netplay"
timeout --kill-after=2s 60s "$qemu" -cpu cortex-a9 "$CARGO_TARGET_DIR/$musl/release/rust-gp-driver" "$tmp/bridge"
scenarios=(normal)
if [[ "$mode" == outage ]]; then scenarios=(recovery abort); fi
for scenario in "${scenarios[@]}"; do
    timeout --kill-after=2s 120s "$qemu" -cpu cortex-a9 "$CARGO_TARGET_DIR/$musl/release/rust-gp-netplay" "$tmp/bridge" "$scenario"
done
