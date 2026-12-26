#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
capture="${CAPTURE_PATH:-$tmp/samples.txt}"
events="${EVENTS_PATH:-$tmp/events.txt}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s audio_tb -o "$tmp/audio" rtl/event_gate.sv rtl/test_pulse.sv tests/audio_tb.sv
timeout --kill-after=2s 30s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/audio" +capture="$capture" +events="$events"
