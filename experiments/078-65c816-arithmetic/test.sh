#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O tests/reference.rs -o "$tmp/reference"
"$tmp/reference" > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors.txt"
prev=../076-65c816-stack-calls
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O "$prev/tests/reference.rs" -o "$tmp/previous-reference"
"$tmp/previous-reference" > "$tmp/previous.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/previous" rtl/cpu816.sv "$prev/tests/tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/previous" "+vectors=$tmp/previous.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s calls_tb -o "$tmp/calls" rtl/cpu816.sv "$prev/tests/calls_tb.sv"
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/calls"
# Test the augmented CPU in the real nested-call rollback integration.
(
    cd ../077-65c816-stack-rollback
    source sources.sh
    sources[0]=../078-65c816-arithmetic/rtl/cpu816.sv
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/integrated" "${sources[@]}" tests/tb.sv
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/integrated"
)
