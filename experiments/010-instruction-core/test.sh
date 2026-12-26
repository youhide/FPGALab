#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
cargo fmt --check
cargo run --locked --quiet > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s cpu_tb -o "$tmp/cpu" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv ../009-hybrid-state/rtl/hybrid_rollback.sv rtl/tiny_cpu.sv rtl/memory_arbiter.sv tests/cpu_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/cpu" +vectors="$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s arbiter_tb -o "$tmp/arbiter" ../006-streamed-checkpoints/tests/memory_model.sv rtl/memory_arbiter.sv tests/arbiter_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/arbiter"
