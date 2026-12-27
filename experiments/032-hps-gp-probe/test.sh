#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s gp_echo_tb -o "$tmp/probe" rtl/gp_echo.sv tests/gp_echo_tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
