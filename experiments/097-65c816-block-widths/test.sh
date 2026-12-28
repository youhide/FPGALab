#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${RUSTC:-rustc}" --edition=2021 -Dwarnings -O tests/reference.rs -o "$tmp/reference"
if [[ "${FULL_DIFFERENTIAL:-0}" == 1 ]];then
    "$tmp/reference" > "$tmp/vectors.txt"
    python3 tests/coverage.py "$tmp/vectors.txt"
    count=968672
else
    "$tmp/reference" --moves > "$tmp/vectors.txt"
    count=24576
fi
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/tb" rtl/cpu816.sv tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/tb" "+vectors=$tmp/vectors.txt" "+count=$count"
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
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s control_tb -o "$tmp/control" rtl/cpu816.sv tests/control_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/control"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s scheduler_tb -o "$tmp/scheduler" rtl/cpu816.sv tests/scheduler_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/scheduler"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s composite_tb -o "$tmp/composite" rtl/cpu816.sv rtl/frame816.sv tests/composite_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/composite"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s alias_tb -o "$tmp/alias" rtl/cpu816.sv tests/alias_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/alias"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s boundary_tb -o "$tmp/boundary" rtl/cpu816.sv tests/boundary_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/boundary"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s max_move_tb -o "$tmp/max" rtl/cpu816.sv tests/max_move_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/max"
# Re-run the memory ALU and RMW integrated rollback using this CPU.
(
    cd ../090-65c816-memory-netplay
    source sources.sh
    sources[0]=../097-65c816-block-widths/rtl/cpu816.sv
    sources[1]=../097-65c816-block-widths/rtl/frame816.sv
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/integrated" "${sources[@]}" ../097-65c816-block-widths/tests/integrated_tb.sv
    "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/integrated"
    "${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s network_tb -o "$tmp/console" "${sources[@]}" tests/network_tb.sv
    {
        printf '#!/usr/bin/env bash\nexec '
        printf '%q ' "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console"
        printf '\n'
    } > "$tmp/run"
    chmod +x "$tmp/run"
    timeout --kill-after=3s 150s python3 -B tests/network.py "$tmp/run"
)
