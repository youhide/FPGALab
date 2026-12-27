#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo run --locked --quiet > "$tmp/vectors.mem"
cmp vectors.mem "$tmp/vectors.mem"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s selftest_tb -o "$tmp/selftest" rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv tests/selftest_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/selftest"
