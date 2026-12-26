# Experiment 001 · Frame Sync

**Question:** Can an FPGA state machine and a software implementation execute a shared deterministic game, using only player inputs and a common checkpoint format?

This is a deliberately small, original two-player rally model. It is not a Nintendo core, an emulator frontend, or a deployable online gaming service.

![Rally snapshot at frame 600, rendered from the final checkpoint](snapshot.svg)

*Illustration of the actual final localhost-demo state, not a physical HDMI capture.*

## What is implemented

| Component | Status |
|---|---|
| Fixed-width rally state, reset, frame step, checkpoint save/restore | RTL simulated and Rust tested |
| Full-state cross-implementation comparison | 10,642 transitions passed (plus malformed checkpoint guard) |
| Software rollback with bounded history | 5 Rust tests total, including reordered batches of late inputs |
| UDP input packet format | 600-frame localhost exchange, 1,200 datagrams, both peers and reference equal |
| Real FPGA peer, video output, hardware rollback | Not implemented or tested |
| Public Internet sessions, authentication, reliability and NAT traversal | Not implemented |

## Run the experiment

```sh
bash test.sh
```

Or run the parts separately:

```sh
cargo test --locked
cargo run --locked --bin udp-demo
cargo run --locked --bin frame-sync > trace.txt
iverilog -g2012 -s rally_tb -o /tmp/rally rtl/rally.sv tests/rally_tb.sv
vvp /tmp/rally +vectors=trace.txt
```

Expected local demo: `checkpoint = 0000000003000400172b302600000258`.

The trace records reset, step, checkpoint restore and idle cycles. Directed cases cover paddle contact, vertical wall contact, goals, score/frame wraparound; reproducible pseudorandom cases exercise the state machine over 10,000 additional game ticks. The testbench compares every bit, not just scores.

The UDP demo runs both players as separate threads bound to temporary loopback ports. It exchanges input datagrams for each frame and verifies the final state against a third, local reference. The demo explicitly rejects unexpected packets and times out if a packet is missing. It does not implement reliable internet transport, real-time pacing, interactive controls, or hardware input.

[Read the study and measured results →](RESULTS.md)

## State contract, version 1

One logical tick uses a pair of button masks. Bit 0 = up, bit 1 = down; both held = neutral. A tick moves each paddle two cells, clamped to 0–96, then moves the ball one cell on each axis within a 160×120 field. Paddle contact uses the new vertical ball position and the new paddle positions. Goals reset the ball to the center. Frame and score counters wrap modulo their widths.

The canonical 16-byte checkpoint is little-endian; indices below are bit positions of the corresponding 128-bit integer. Reserved bits must be zero.

| Bits | Field |
|---|---|
| 31:0 | Frame counter |
| 39:32, 47:40 | Left/right paddle top |
| 55:48, 63:56 | Ball X/Y |
| 64, 65 | East/south direction bits |
| 71:66 | Reserved |
| 87:72, 103:88 | Left/right scores |
| 127:104 | Reserved |

RTL reset wins over restore, which wins over frame step. Invalid restore values hold the current state. Idle cycles do not change state. A future video renderer must remain independent of these step enables so waiting on network input does not stop display timing.

The illustrative input packet is 18 bytes: four magic/version bytes (`FL01`), 64-bit session ID, 32-bit frame number, player index, button mask. Multibyte values are little-endian. The session ID is a demo discriminator, not authentication; this must not be used as an Internet protocol.

## Hardware path

The RTL module is platform-neutral, with explicit clock, reset, tick, restore, input and state ports. For MiSTer, the next task is to implement a platform adapter for the Cyclone V HPS/FPGA interface and an independent raster path, then compile a board-specific bitstream using a supported Quartus version. A real board test must verify reset, state transfer, controller mapping, clock-domain crossings, HDMI and timing closure.

The Rust timeline is intentionally small and bounded (one 128-bit checkpoint per retained frame plus input records). It can replace late inputs and replay to the present. A future rollback implementation must account for replay throughput, output suppression during replay, audio correction, network loss and confirmed-frame bookkeeping. Software replay success is not proof that an FPGA can replay quickly enough.
