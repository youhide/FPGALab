#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
prev=../097-65c816-block-widths
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O "$prev/tests/reference.rs" -o "$tmp/reference"
"$tmp/reference" > "$tmp/vectors"
python3 "$prev/tests/coverage.py" "$tmp/vectors"
python3 tests/refusals.py "$tmp/vectors"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv "$prev/tests/tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors" +count=968672
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s alu_tb -o "$tmp/alu" rtl/cpu816.sv "$prev/tests/alu_tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/alu"
