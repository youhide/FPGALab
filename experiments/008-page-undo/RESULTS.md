# Study 008 · First-write page before-images

![Measured results from the documented experiment](results-evidence.svg)

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64 and Icarus Verilog 12.0.
- Simulate 16 KiB of live memory, 128-byte pages and a four-frame undo history over the same variable-latency, word-acknowledging memory model used by the checkpoint experiments.
- The test-only reference stores full snapshots independently. It initializes deterministic 32-bit data, applies the same logical writes, and rewinds using its complete snapshots. Compare all 4,096 live words after each selected command.
- Sparse case: eight successive frames each write two pages (one address is written twice), undo four frames, execute three alternative frames each writing one page, then undo a further two frames. Count words written to the undo log before the separate dense/empty/fault trials.
- Empty case: execute and undo a frame with no writes.
- Dense case: write one word in every page; expect exactly one full-size before-image, then rewind and compare.
- Reject writes outside an open frame, rewinds inside an open frame and unavailable/current/future frames. Inject memory read error before an intercepted write; verify live state is unchanged. Inject failure mid-undo; verify the frame counter remains fixed and the engine quarantines. Explicitly reset/reinitialize simulated live memory before continuing.

## Results — 2026-12-26

| Measure | Result |
|---|---:|
| Sparse committed frames | 11 |
| Sparse logged words | 608 |
| Full-copy baseline: 11 × 4,096 words | 45,056 |
| Sparse logged bytes | 2,432 |
| Full-copy baseline bytes | 180,224 |
| Reduction in copied checkpoint payload | **98.65%** |
| Empty-frame log words | 0 |
| Dense-frame log words | 4,096 (full-copy payload) |
| Successful commands, all cases | 198 |
| Rejected/faulted commands | 7 |
| Exact live-memory word comparisons | 90,112 |
| Total accepted log writes, all cases | 4,809 |
| Total accepted log reads, all cases | 4,426 |
| First-write failure prevented requested mutation | Passed |
| Failed undo held published frame and quarantined | Passed |

The reduction is for the **synthetic sparse pattern and checkpoint payload writes**. Full snapshots and page captures both require reading live state; undo read traffic, ordinary writes, metadata, request overhead and output buffering are separate. Each before-image is written once per dirty page per frame; repeated writes to the same page are not charged as new page captures.

## Interpretation

The experiment demonstrates an alternative to copying full snapshots and replaying through them. Sparse mutations benefit dramatically; touching every page costs the same checkpoint payload as a full snapshot. The current memory layout reserves 4 × 16 KiB of undo storage plus live memory, so the result is not a storage-footprint saving or real FPGA timing result. The before-image log is a standalone memory subsystem; it must be combined with complete device/register state, actual core write paths and deterministic replay before claiming console support.
