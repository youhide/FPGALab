#!/usr/bin/env bash
sources=(
  rtl/console_ram.sv rtl/console_top.sv
  ../008-page-undo/rtl/page_undo.sv ../009-hybrid-state/rtl/hybrid_rollback.sv
  ../010-instruction-core/rtl/memory_arbiter.sv ../010-instruction-core/rtl/tiny_cpu.sv
  ../011-frame-presenter/rtl/frame_presenter.sv
  ../012-confirmed-audio/rtl/event_gate.sv ../012-confirmed-audio/rtl/test_pulse.sv
  ../013-console-integration/rtl/confirmation_bridge.sv ../013-console-integration/rtl/console_renderer.sv
)
