# Study 009 · Coordinated register and incremental memory rollback

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

A bounded ring of small register checkpoints plus incremental RAM before-images can provide an exact rewind/replay path without full RAM copies, provided that every mutable part of the machine participates in the same frame transaction.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64 and Icarus Verilog 12.0.
- Simulated core with a 128-bit register checkpoint: frame, accumulator, PRNG and flags. It sends two acknowledged writes to the 16 KiB memory per step. The pattern mutates one 128-byte page per frame.
- Coordinator uses four retained register checkpoints, four input records, and the page undo mechanism from study 008. A correction rewinds memory, restores the associated registers and replays both together.
- Execute directed corrections at maximum, intermediate and recent depths, a repeated correction of a corrected timeline, and ring eviction. Then apply a fixed pseudorandom sequence of additional advances and late corrections covering both players and multiple depths.
- Independent behavioral oracle reconstructs every register and all 4,096 RAM words from the complete corrected input sequence. Compare the state on each completed command, check memory and core frame numbers, and verify no intermediate published registers escape while busy.
- Inject a failure during a first-write before-image capture: the core must remain at the previous registers, RAM must remain unchanged for this tested fault pattern, and the controller must quarantine. Explicit reinitialization of memory with shared reset permits further successful execution.

## Results — 2026-12-26

| Measure | Result |
|---|---:|
| Successful host commands | 55 |
| Rejected/faulted host commands | 4 |
| Exact complete-register comparisons | 61 |
| Exact RAM word comparisons | 249,856 |
| RAM bytes checked across complete-state comparisons | 999,424 |
| Accepted undo-log word writes | 3,305 |
| Accepted undo-log word reads | 2,368 |
| Partial before-image failure isolated | Passed |
| Coordinated reset and subsequent execution | Passed |
| Observed premature register-publication violations | 0 |

Traffic counters include repeat captures during replay and the injected fault. The register test verifies the whole 128-bit value, not merely the frame counter. The independent oracle recomputes the final memory from scratch, rather than reusing the RTL history.

## Interpretation

This supports coordination of exact register checkpoints with incremental memory undo for the tested machine. It is a stronger integration than independently validating RAM or registers alone. A commercial console would additionally need cycle-accurate CPU/peripheral state, comprehensive memory bus interception, determinism testing, output isolation, network pacing, and independently measured performance. None of those broader claims are made by this study.
