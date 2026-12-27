#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Run where the immutable self-test ROM lives; no generated file is required in the repository.
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s status_tb -o "$tmp/status" rtl/status_video.sv rtl/status_top.sv ../023-board-selftest/rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv tests/status_tb.sv
capture="$(realpath "${CAPTURE_DIR:-$tmp}")"
cd ../023-board-selftest
timeout --kill-after=2s 90s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/status" +good="$capture/pass.ppm" +bad="$capture/fail.ppm"
python3 ../024-board-status-video/tests/verify_capture.py "$capture/pass.ppm" "$capture/fail.ppm"
