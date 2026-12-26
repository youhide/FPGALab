#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
capture="${CAPTURE_PATH:-$tmp/console.ppm}"
pcm="${PCM_PATH:-$tmp/samples.txt}"
python3 tests/reference.py > "$tmp/reference.txt"
"${IVERILOG:-iverilog}" ${IVERILOG_FLAGS:-} -g2012 -s console_tb -o "$tmp/console" ../006-streamed-checkpoints/tests/memory_model.sv ../008-page-undo/rtl/page_undo.sv ../009-hybrid-state/rtl/hybrid_rollback.sv ../010-instruction-core/rtl/memory_arbiter.sv ../010-instruction-core/rtl/tiny_cpu.sv ../011-frame-presenter/rtl/frame_presenter.sv ../012-confirmed-audio/rtl/event_gate.sv ../012-confirmed-audio/rtl/test_pulse.sv rtl/confirmation_bridge.sv rtl/console_renderer.sv tests/console_tb.sv
timeout --kill-after=2s 60s "${VVP:-vvp}" ${VVP_FLAGS:-} "$tmp/console" +reference="$tmp/reference.txt" +capture="$capture" +pcm="$pcm"
