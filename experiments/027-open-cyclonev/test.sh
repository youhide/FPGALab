#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s probe_tb -o "$tmp/probe" rtl/blink.v rtl/selftest_probe.sv ../023-board-selftest/rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv tests/probe_tb.sv
cd ../023-board-selftest
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
