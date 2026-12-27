#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
python3 tests/decode.py
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/probe" "${sources[@]}" tests/probe_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/history" "${sources[@]}" tests/history_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/history"
