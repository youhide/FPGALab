# Study 007 · Integrated memory-backed rollback

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

If checkpoint export and staged import are explicit transactions, a rollback controller can coordinate a memory-resident core without requiring a full-state parallel interface or publishing incomplete restoration.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Icarus Verilog 12.0.
- A simulated core with 4,096 32-bit mutable state words (16 KiB) maintains an active and staging bank. Its first word is the frame counter; each step changes that word and two deterministic locations in memory based on the selected inputs.
- Four logical checkpoints reside in five physical banks of the external memory model, as validated in study 006. The memory model supplies variable response latency and request backpressure. The scheduler exchanges only control and completion/frame tags with the core, while 32-bit state words stream between storage and the core.
- Perform normal frame progression, delayed changes to the oldest retained frame, repeated corrections using regenerated history, eviction rejection and a recent correction.
- After each host result, use an independent behavioral oracle to rebuild all 4,096 words from the complete corrected input history and compare the active core word by word. A publication pulse is forbidden during a busy operation.
- Inject an error during a snapshot import and verify that the incomplete staging bank is not activated, then reset. Inject a save/export error and verify that no new frame is executed. Both faults quarantine the controller, and successful progression resumes after shared reset.

## Results — 2026-12-26

| Metric | Result |
|---|---:|
| Successful host commands | 14 |
| Rejected or faulted commands | 4 |
| Exact 32-bit word comparisons | 86,016 |
| Bytes compared across complete-state checks | 344,064 |
| Checkpoint save requests | 22 |
| Checkpoint restore requests | 5 |
| Core step requests (including replay) | 21 |
| Longest host command | 123,026 simulated clock edges |
| Incomplete restore activated | 0 observed |
| Partial write advanced core / partial state published | 0 observed |
| Fault quarantine and successful reset recovery | Passed |

Counts of store operations include the deliberately failing transactions. The longest command includes full snapshot streaming, restoration, replay and memory stalls; it is not a measured time on a board.

## Interpretation

The experiment integrates the previous storage and rollback concepts for an actual word-array simulation state. The result supports separating orchestration, state streaming and the core implementation. Its deliberately simple one-word memory protocol also exposes the next performance bottleneck: copying complete checkpoints on each replay step is expensive in simulated cycles. No physical clock speed, DDR bandwidth, FPGA footprint, accuracy against any commercial console, or video/audio continuity has been measured.
