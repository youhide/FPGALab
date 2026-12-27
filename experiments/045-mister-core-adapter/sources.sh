# Explicit original laboratory modules, documented separately from upstream framework.
sources=(../016-synthesis-baseline/rtl/console_ram.sv
    ../009-hybrid-state/rtl/hybrid_rollback.sv
    ../010-instruction-core/rtl/memory_arbiter.sv
    ../030-pipelined-cpu/rtl/tiny_cpu.sv
    ../041-shared-clock-scanout/rtl/scaled_presenter.sv
    ../012-confirmed-audio/rtl/event_gate.sv
    ../012-confirmed-audio/rtl/test_pulse.sv
    ../013-console-integration/rtl/confirmation_bridge.sv
    ../013-console-integration/rtl/console_renderer.sv
    ../017-host-mailbox/rtl/host_mailbox.sv
    ../021-shared-page-pool/rtl/pooled_undo.sv
    ../022-bounded-console-pool/rtl/pool_adapter.sv
    ../042-hps-scaled-console/rtl/pooled_console_top.sv
    ../042-hps-scaled-console/rtl/pooled_mailbox_console.sv
    ../035-gp-mailbox/rtl/gp_mailbox.sv
    ../043-mister-extension/rtl/ext_gp_bridge.sv
    ../044-audio-pacer/rtl/pcm_pacer.sv)
