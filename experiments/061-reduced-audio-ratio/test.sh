#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")";tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
sed 's/^module pcm_pacer/module legacy_pacer/' ../044-audio-pacer/rtl/pcm_pacer.sv > "$tmp/legacy.sv"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s equiv_tb -o "$tmp/equiv" "$tmp/legacy.sv" rtl/pcm_pacer.sv tests/equiv_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/equiv"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pcm_tb -o "$tmp/pacer" rtl/pcm_pacer.sv ../044-audio-pacer/tests/pcm_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/pacer"
