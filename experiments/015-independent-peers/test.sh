#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s network_console_tb -o "$tmp/console" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv ../009-hybrid-state/rtl/hybrid_rollback.sv ../010-instruction-core/rtl/memory_arbiter.sv ../010-instruction-core/rtl/tiny_cpu.sv ../011-frame-presenter/rtl/frame_presenter.sv ../012-confirmed-audio/rtl/event_gate.sv ../012-confirmed-audio/rtl/test_pulse.sv ../013-console-integration/rtl/confirmation_bridge.sv ../013-console-integration/rtl/console_renderer.sv ../014-network-console/tests/network_console_tb.sv
timeout --kill-after=2s 120s python3 -B tests/independent.py "$tmp/console"
