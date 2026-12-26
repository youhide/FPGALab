# Experiment 006 · Streamed Checkpoints

**Question:** Can the architecture store larger rollback checkpoints through a narrow memory interface without exposing partially written states?

![Streamed checkpoint storage with shared staging bank](architecture.svg)

Previous experiments used complete checkpoints on a wide bus. That is useful for a tiny state machine, but a real console's memory and internal registers require a different approach. This experiment introduces word-stream checkpoint storage with a single reusable staging bank shared by all logical slots.

## Reproduce

```sh
cd experiments/006-streamed-checkpoints
bash test.sh
```

The simulation stores four logical 16 KiB snapshots using five physical memory banks (80 KiB total) and a 32-bit transaction bus. The external memory model introduces variable request/response delays and errors; the test verifies readback word by word, including interrupted writes at the final acknowledgment.

[Read the study and results →](RESULTS.md)

## Architecture

- **Logical slot table:** each slot holds a bank index, a 32-bit tag (for example, a frame number) and a validity bit.
- **Shared staging bank:** a save streams all words to the one unused bank. Existing slots remain mapped to their previous banks.
- **Atomic mapping update:** after the final successful acknowledgment, rotate the new bank into the requested slot, publish its tag and reclaim the previously mapped bank. A memory error or cancellation does not modify the committed map.
- **Streaming restore:** request one word at a time from the mapped bank and hold each returned word stable until the consumer accepts it. A failed or cancelled read is a partial stream: the consumer must not commit a restored core state until successful completion.
- **Cancellation:** a request that has already been accepted is drained before cancellation returns. If a memory response never arrives, the controller cannot safely complete that cancellation; integration must define a watchdog/reset policy for both endpoints.
- **Reset:** invalidates all logical checkpoints and resets bank mapping metadata; it does not erase external memory. Reset must also flush outstanding memory requests.

Both producer and consumer use ready/valid flow control. Each external memory word request has exactly one response; write acknowledgments must mean the word is available to subsequent reads. The controller serializes operations by design and does not expose partially committed slots.

For N logical slots of B bytes, one additional staging bank uses (N+1) × B bytes. This is B extra bytes rather than N × B additional bytes for a full duplicated bank per slot. The experiment intentionally avoids allocating a separate staging bank to every checkpoint.

## Hardware boundary

This is not yet integrated into the live rollback scheduler; it verifies an independent storage building block. The default logical and physical memory sizes are modeled in simulation, not implemented in a specific FPGA memory primitive. Larger sizes, burst transfers, clock domains, real DDR timing, checkpoint completeness and atomic restore into the actual core are open research and integration tasks.
