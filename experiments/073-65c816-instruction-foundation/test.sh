#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O tests/reference.rs -o "$tmp/reference"
"$tmp/reference" > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s program_tb -o "$tmp/program" rtl/cpu816.sv tests/program_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/program"
