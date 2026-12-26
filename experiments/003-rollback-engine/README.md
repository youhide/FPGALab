# Experiment 003 · Rollback Engine

Can a reusable RTL controller handle delayed inputs, checkpoint restoration and deterministic replay **inside the circuit**, without copying the game logic into the rollback controller?

![Rollback engine architecture](architecture.svg)

This experiment separates the rollback scheduling logic from the actual state machine. A bounded history records inputs and checkpoints; when an input is corrected, the controller restores the checkpoint for that frame and replays the retained sequence. The externally published state remains unchanged until the corrected timeline is ready.

## Reproduce

```sh
cd experiments/003-rollback-engine
bash test.sh
```

The Rust reference generates deterministic command vectors; Icarus Verilog checks the circuit result and timing (in simulated cycles) against those vectors. A second testbench connects the same controller to an unrelated 64-bit accumulator core and exercises frame-counter wraparound using a four-frame window.

[Full study, measurements and limitations →](RESULTS.md)

## Port contract

The controller is an independent SystemVerilog block with no dependency on the Rally module.

- `STATE_BITS` sizes the checkpoint; `WINDOW_BITS` sets the power-of-two history capacity. Supported by this study: 128 bits/32 entries and 64 bits/4 entries. The checkpoint must include a 32-bit frame number in bits 31:0.
- One synchronous clock and reset. The attached core must advance exactly one logical frame on the edge with `core_step`, restore the complete supplied checkpoint on `core_restore`, and otherwise hold its state. Reset must match `RESET_CHECKPOINT`.
- The host submits commands only when `ready` is high: operation 1 advances with two two-bit input masks; operation 2 revises one player's input for an already executed frame.
- A completed command pulses `done`, with `rejected` indicating an invalid operation or an unavailable correction. Out-of-window, current-frame and future-frame corrections leave the state unchanged.
- `published_state` changes only at completion or reset. This isolates intermediate replay states from consumers; it does not by itself implement a display or audio pipeline.

With a depth of N, the tested one-cycle-core design takes 2N+3 rising edges from acceptance to completion, including acceptance. A normal advance takes 3 edges. A rejected command completes on the acceptance edge. This is an architectural cycle count, **not physical performance or a timing-closure result**.

The controller stores N full checkpoints, N four-bit input records and N validity bits. A 128-bit / 32-frame configuration therefore has 4,256 logical history bits (532 bytes), plus control registers and current state. The actual FPGA resource mapping depends on synthesis.

## Next

A real console core may need many cycles to snapshot, restore or advance a frame, so the next architectural step is a request/acknowledgment interface for variable-latency operations. Subsequent studies can integrate a live rollback transport and continuous video path, test prediction and audio correction, and measure FPGA resources/timing. No bitstream or physical hardware is claimed here.
