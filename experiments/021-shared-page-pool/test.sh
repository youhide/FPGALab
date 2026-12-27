#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pool_tb -o "$tmp/pool" rtl/pooled_undo.sv ../006-streamed-checkpoints/tests/memory_model.sv tests/pool_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/pool"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pool_wrap_tb -o "$tmp/wrap" rtl/pooled_undo.sv tests/pool_wrap_tb.sv
timeout --kill-after=2s 20s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/wrap"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pooled_ram_tb -o "$tmp/top" rtl/pooled_undo.sv rtl/pooled_ram_top.sv ../010-instruction-core/rtl/memory_arbiter.sv ../016-synthesis-baseline/rtl/console_ram.sv tests/pooled_ram_tb.sv
timeout --kill-after=2s 20s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/top"
