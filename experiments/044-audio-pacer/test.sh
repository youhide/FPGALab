#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s pcm_tb -o "$tmp/pacer" rtl/pcm_pacer.sv tests/pcm_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/pacer"
