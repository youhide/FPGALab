#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 tests/decode.py
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" "${sources[@]}" tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/history" "${sources[@]}" ../074-65c816-pooled-replay/tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/history"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s admission_tb -o "$tmp/admission" "${sources[@]}" tests/admission_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/admission"
