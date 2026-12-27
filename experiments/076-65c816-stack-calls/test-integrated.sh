#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../075-65c816-offline-fit"
source sources.sh
replaced=0
for i in "${!sources[@]}"; do
    if [[ "${sources[i]}" == ../073-65c816-instruction-foundation/rtl/cpu816.sv ]];then
        sources[i]=../076-65c816-stack-calls/rtl/cpu816.sv
        replaced=$((replaced+1))
    fi
done
[[ "$replaced" == 1 ]]
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/probe" "${sources[@]}" tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/history" "${sources[@]}" ../074-65c816-pooled-replay/tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/history"
