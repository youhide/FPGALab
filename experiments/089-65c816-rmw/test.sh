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
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s address_tb -o "$tmp/address" rtl/cpu816.sv tests/address_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/address"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s indirect_tb -o "$tmp/indirect" rtl/cpu816.sv tests/indirect_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/indirect"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s alu_tb -o "$tmp/alu" rtl/cpu816.sv tests/alu_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/alu"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s rmw_tb -o "$tmp/rmw" rtl/cpu816.sv tests/rmw_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/rmw"
# Re-run the mutable-pointer integrated rollback using this CPU.
(
    cd ../086-65c816-pointer-rollback
    source sources.sh
    sources[0]=../089-65c816-rmw/rtl/cpu816.sv
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/integrated" "${sources[@]}" tests/tb.sv
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/integrated"
)
