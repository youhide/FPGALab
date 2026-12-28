#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 generate_fixture.py "$tmp/fixture.sv"
cmp rtl/snes_diagnostic_fixture.sv "$tmp/fixture.sv"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s probe_tb -o "$tmp/probe" "${sources[@]}" tests/probe_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
