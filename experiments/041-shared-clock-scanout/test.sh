#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s scaled_tb -o "$tmp/probe" rtl/scaled_presenter.sv tests/scaled_tb.sv
args=(); if [[ -n "${CAPTURE_PATH:-}" ]]; then args+=("+capture=$CAPTURE_PATH"); fi
timeout --kill-after=2s 120s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe" "${args[@]}"
