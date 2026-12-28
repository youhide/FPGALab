#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/probe" "${sources[@]}" tests/probe_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
python3 tests/carry.py
bash test-cpu.sh
