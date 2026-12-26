#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo test --locked
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s predictive_bridge -o "$tmp/bridge" ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv ../003-rollback-engine/rtl/rally_rollback.sv rtl/bridge_tb.sv
for offset in 0 11 29; do
    timeout --kill-after=2s 30s cargo run --locked --quiet -- "$tmp/bridge" "$offset"
done
