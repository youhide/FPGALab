#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
source sources.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s tb -o "$tmp/test" "${sources[@]}" tests/tb.sv
"${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/test"
