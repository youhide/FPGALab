#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo test --locked
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s bridge_tb -o "$tmp/bridge" ../001-frame-sync/rtl/rally.sv rtl/bridge_tb.sv
timeout --kill-after=2s 30s cargo run --locked --quiet -- "$tmp/bridge"
