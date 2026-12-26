#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo run --locked --quiet --manifest-path ../003-rollback-engine/Cargo.toml > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s transaction_tb -o "$tmp/transaction" ../001-frame-sync/rtl/rally.sv rtl/transactional_rollback.sv tests/delayed_rally.sv tests/transaction_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/transaction" +vectors="$tmp/vectors.txt"
