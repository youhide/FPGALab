#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O tests/reference.rs -o "$tmp/reference"
"$tmp/reference" > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors.txt"
# Run the existing independent reference/model and actual-memory program
# against the augmented CPU, not the old module.
prev=../073-65c816-instruction-foundation
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O "$prev/tests/reference.rs" -o "$tmp/previous-reference"
"$tmp/previous-reference" > "$tmp/previous.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/previous" rtl/cpu816.sv "$prev/tests/tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/previous" "+vectors=$tmp/previous.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s program_tb -o "$tmp/program" rtl/cpu816.sv "$prev/tests/program_tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/program"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s calls_tb -o "$tmp/calls" rtl/cpu816.sv tests/calls_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/calls"
bash test-integrated.sh
