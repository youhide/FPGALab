# Experiment 008 · Page Undo

**Question:** Can an incremental before-image log reduce checkpoint traffic when only a small portion of a core's memory changes each frame?

![First-write page history architecture](architecture.svg)

The full-copy approach in [Streamed Rollback](../007-streamed-rollback) is a correctness baseline, but repeatedly copying the entire state is costly. This alternative intercepts writes and records a page's old contents once per frame, just before the first mutation. Later writes to the same page do not copy it again. To rewind, the controller restores those pages from the newest retained frame back to the requested frame.

## Reproduce

```sh
cd experiments/008-page-undo
bash test.sh
```

[Read the study and results →](RESULTS.md)

## Design

- A 16 KiB memory contains 128 pages of 128 bytes (32 words). Four frame-history banks retain before-images. The controller intercepts all logical writes between begin/end-frame commands.
- The per-frame dirty bitmap records which pages were copied successfully. A first write to a page reads its entire original contents into the frame's reserved log bank, then applies the requested word write. Repeated writes use the original before-image.
- Rewind is accepted only with a closed frame and available history. Frames are undone in reverse order; the log entry becomes invalid as each frame is undone. The published frame counter changes only after the requested rollback completes. Replayed game inputs can then generate a new history.
- A memory response error quarantines the controller. A failed before-image capture prevents the intercepted write; a failure during a rewind may leave the privately held memory partially restored, so fault freezes the published frame and requires a shared reset/reinitialization. Consumers must never expose partial memory.
- The test controller reserves a worst-case full-size log bank for every history entry. **This cuts traffic for sparse workloads, not reserved storage.** A packed page allocator or compressed log would be a further experiment.

All accesses must go through the interceptor (including DMA and other writers) for a real core to use this scheme. Registers, video/audio device state and any external side effects require separate rollback coverage. Frame-level publication is accounting only; actual output buffering remains to be implemented.

No physical timing, synthesis utilization, or game-specific result is claimed.
