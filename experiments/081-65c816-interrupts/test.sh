#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O tests/reference.rs -o "$tmp/reference"
"$tmp/reference" > "$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s interrupt_tb -o "$tmp/irq" rtl/cpu816.sv tests/interrupt_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/irq"
# Integrate the compatibility wrapper into the preceding rollback core.
(
    cd ../079-65c816-stack-arithmetic-fit
    source sources.sh
    sources[0]=../081-65c816-interrupts/rtl/cpu816.sv
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/integrated" "${sources[@]}" tests/history_tb.sv
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/integrated"
)
