#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo test --locked
cargo run --locked --quiet --bin udp-demo
cargo run --locked --quiet --bin frame-sync > "$tmp/trace.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s rally_tb -o "$tmp/rally" rtl/rally.sv tests/rally_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/rally" +vectors="$tmp/trace.txt"
