#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src="$PWD"; cpu="$(realpath ../030-pipelined-cpu)"; gp="$(realpath ../035-gp-mailbox)"; drv="$(realpath ../037-rust-gp-driver)"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="$tmp/target"
target=armv7-unknown-linux-musleabihf
qemu="${QEMU_ARM:-qemu-arm}"
export CARGO_TARGET_ARMV7_UNKNOWN_LINUX_MUSLEABIHF_LINKER=rust-lld
export RUSTFLAGS="-C link-self-contained=yes -C target-feature=+crt-static"
"$qemu" --version
cargo build --locked --release --target "$target"
file "$CARGO_TARGET_DIR/$target/release/bootstrap-console"
cd ../022-bounded-console-pool
source ./sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../010-instruction-core/rtl/tiny_cpu.sv ]]; then sources[i]="$cpu/rtl/tiny_cpu.sv"; replaced=$((replaced+1)); fi
done
[[ "$replaced" == 1 ]] || exit 2
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s gp_port_bridge -o "$tmp/bridge" "${sources[@]}" "$gp/rtl/gp_mailbox.sv" "$drv/tests/gp_port_bridge.sv"
cd "$src"
for scenario in normal recovery abort; do
    timeout --kill-after=2s 120s "$qemu" -cpu cortex-a9 "$CARGO_TARGET_DIR/$target/release/bootstrap-console" "$tmp/bridge" "$scenario"
done
