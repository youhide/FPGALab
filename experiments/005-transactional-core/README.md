# Experiment 005 · Transactional Core Interface

**Question:** Can the rollback scheduler support a core that cannot complete every logical frame or restore operation in one clock?

![Transactional core interface](architecture.svg)

The fixed-cycle interface from [Rollback Engine](../003-rollback-engine) is useful for small state machines. Real consoles may take thousands of clocks per frame and have slower checkpoint storage. This sibling experiment introduces an explicit request/response interface with backpressure, while preserving the bounded history and atomic published-state semantics.

## Reproduce

```sh
cd experiments/005-transactional-core
bash test.sh
```

The test reuses the independent Rust-generated vectors from experiment 003. An RTL adapter deliberately varies request acceptance and completion timing. The test also corrupts responses and resets with a request in flight.

[Read the results and limitations →](RESULTS.md)

## Interface

All signals are synchronous to a shared clock. Request and response payloads must stay stable while valid and waiting for ready. There is exactly one outstanding operation, eliminating reordering on the local core interface.

| Transaction | Request | Required response |
|---|---|---|
| Step | Two input masks | Full canonical checkpoint advanced by one frame |
| Restore | Complete checkpoint | Exact restored checkpoint |

The engine waits for acknowledgment before recording the next state or replaying another frame. It verifies that the response frame is the expected frame number; during restore, it also compares every checkpoint bit with the requested checkpoint. Unexpected responses quarantine the engine: the published state remains unchanged, `fault` is asserted, and only shared synchronous reset clears the fault. This does not constitute arbitrary corruption detection for a step returning the expected frame; a larger design needs stronger state integrity and external peer comparison.

The ready/valid host command interface accepts advance/correct requests as in experiment 003. `STATE_BITS` and `WINDOW_BITS` define the full-state payload and history depth; the frame counter remains bits 31:0. A core implementation could take variable cycles to produce its response. This experiment still uses a full-width checkpoint bus; a future memory-backed or streaming adapter should avoid treating large console states as parallel registers.

The engine imposes no timeout on a valid core request that never completes. The testbench imposes separate bounds for verification; an eventual hardware integration must provide an appropriate watchdog or cancellation protocol. The entire core and controller must reset together, flushing any in-flight request.

## Next

Explore a word-stream checkpoint interface with external memory, then integrate independent frame pacing and a renderer. No physical synthesis, clock rate, console compatibility or MiSTer bitstream is claimed here.
