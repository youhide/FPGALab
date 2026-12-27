#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)";trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s ext_gp_tb -o "$tmp/bridge" rtl/ext_gp_bridge.sv ../032-hps-gp-probe/rtl/gp_echo.sv tests/ext_gp_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/bridge"
