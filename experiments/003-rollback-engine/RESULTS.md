# Study 003 · Bounded hardware rollback

![Measured results from the documented experiment](results-evidence.svg)

## Question and hypothesis

A deterministic state machine with a complete checkpoint interface can delegate rollback to a separate RTL controller. The controller should restore a past state, adjust one input, replay to the same current frame, and make the corrected state visible atomically at completion without exposing intermediate states.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Rust 1.103 nightly and Icarus Verilog 12.0.
- Reuse the independent Rally model from study 001 as a reference, with a 32-entry software timeline. Generate directed operations for empty history, oldest retained frame, evicted frame, future/current frame, repeated corrections, reset and pseudorandom input/reorder patterns.
- Drive the generic RTL controller with the same operations. Compare exact 128-bit state and accepted/rejected status after every command. Assert that the published state cannot change during a busy command, that requests offered while busy do not advance the state, and that the engine returns to ready on completion.
- Verify the exact structural cycle count for every advance, correction and rejection. Interrupt a correction with reset and assert that history becomes invalid.
- Independently attach a different 64-bit test core with a four-entry history, initialized near 32-bit frame-counter wrap. Compare against hand-derived accumulator and frame values across wrap and eviction.

## Results — 2026-12-26

| Metric | Result |
|---|---:|
| Rally command vectors | 4,201 passed |
| Accepted frame advances | 3,033 |
| Accepted input corrections | 1,007 |
| Rejected out-of-window/current/future inputs | 148 |
| Resets in command vectors | 13 |
| Historical frames resimulated by corrections | 18,406 |
| Maximum correction depth | 32 frames |
| Maximum command duration | 67 simulated rising edges |
| Generic 64-bit / 4-frame controller test | 9 commands passed |
| Reset during replay and subsequent stale-history rejection | Passed |
| Intermediate published state violations | 0 observed |

The 67-edge duration includes command acceptance, one checkpoint restore edge, two edges for every replayed frame, and one final publish edge. At the 4-frame depth, the independent generic test measured 11 edges, as the same equation predicts.

Input history storage is bounded: 32 × (128 checkpoint bits + 4 input bits + 1 valid bit) = 4,256 logical bits, excluding control/core/current-state registers.

**Interpretation:** these results support separating rollback policy from one-cycle checkpointable cores. They do not establish actual FPGA speed, external memory performance, real console compatibility, or a network rollback session. Study 002 separately validated live lockstep communication over impaired local UDP. Combining the two experiments requires a prediction/confirmation protocol and output reconciliation, not simply wiring them together.

## Related work

- [RetroArch netplay internals](https://docs.libretro.com/development/retroarch/netplay/) describe rollback in software emulation.
- [RustyNES](https://github.com/doublegate/RustyNES) documents Rust-based emulation, software netplay and independent MiSTer RTL co-simulation; its documentation distinguishes simulated or built results from physical board testing.
- [MiSTer Gameboy core](https://github.com/MiSTer-devel/Gameboy_MiSTer) already implements save states and rewind, useful context for checkpoint-capable hardware.
- [3s-mister-arm](https://github.com/kimchiman52/3s-mister-arm) describes a different architecture with game logic on the ARM and native FPGA video/audio output.

FPGALab makes no priority claim. Its research focus in this experiment is an independent, parameterized rollback controller in RTL, supported by reproducible tests with more than one core. All experiment logic is original; no external core is incorporated.
