#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s store_tb -o "$tmp/store" rtl/checkpoint_store.sv tests/memory_model.sv tests/store_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/store"
