#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s undo_tb -o "$tmp/undo" ../006-streamed-checkpoints/tests/memory_model.sv rtl/page_undo.sv tests/undo_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/undo"
