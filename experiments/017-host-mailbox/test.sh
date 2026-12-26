#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
source ./sources.sh
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s mailbox_wrap_tb -o "$tmp/wrap" rtl/host_mailbox.sv tests/mailbox_wrap_tb.sv
timeout --kill-after=2s 20s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/wrap"
python3 ../013-console-integration/tests/reference.py > "$tmp/reference.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s mailbox_tb -o "$tmp/console" "${sources[@]}" tests/mailbox_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console" +reference="$tmp/reference.txt" +capture="${CAPTURE_PATH:-$tmp/console.ppm}" +pcm="$tmp/samples.txt"
