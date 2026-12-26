#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
capture="${CAPTURE_PATH:-$tmp/capture.ppm}"
before="${BEFORE_PATH:-$tmp/before.ppm}"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s presenter_tb -o "$tmp/presenter" ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv ../003-rollback-engine/rtl/rally_rollback.sv rtl/frame_presenter.sv rtl/rally_renderer.sv tests/presenter_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/presenter" +capture="$capture" +before="$before"
