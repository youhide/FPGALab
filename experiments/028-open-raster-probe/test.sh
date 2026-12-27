#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s raster_probe_tb -o "$tmp/probe" rtl/raster_probe.sv rtl/raster_registered.sv ../024-board-status-video/rtl/status_top.sv ../024-board-status-video/rtl/status_video.sv ../023-board-selftest/rtl/board_selftest.sv ../001-frame-sync/rtl/rally.sv ../003-rollback-engine/rtl/rollback_engine.sv tests/raster_probe_tb.sv
cd ../023-board-selftest
timeout --kill-after=2s 120 "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/probe"
