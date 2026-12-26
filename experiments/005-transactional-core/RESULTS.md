# Study 005 · Variable-latency handshake and fault containment

![Measured results from the documented experiment](results-evidence.svg)

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Rust 1.103 nightly, Icarus Verilog 12.0.
- Reuse all 4,201 command vectors from study 003 against a new transactional rollback controller rather than the previous single-cycle path.
- The simulation-only Rally adapter uses a deterministic 16-bit LFSR to vary readiness. Accepted operations wait 1–8 additional service cycles before step or restore, then return a checkpoint using a held response.
- Assert request payload stability while backpressured, match all request/response counts, and compare the exact state and result of every host command to the Rust reference.
- Assert no intermediate published checkpoint during replay, and attempt unrelated host commands while the engine is busy.
- Inject an incorrect frame number into a step response and inject an incorrect value with an unchanged frame number into a restore response. Verify fault quarantine, stable published state, rejection of commands until reset, successful post-reset execution, and shared reset of an accepted in-flight operation.

## Results — 2026-12-26

| Metric | Value |
|---|---:|
| Reference state vectors | 4,201 passed |
| Core requests accepted during reference trace | 22,446 |
| Core responses received during reference trace | 22,446 |
| Request backpressure cycles exercised | 23,240 |
| Longest host command | 354 simulated rising edges |
| Wrong-frame step response quarantine | Passed |
| Same-frame corrupted restore response quarantine | Passed |
| Reset recovery and in-flight operation cancellation | Passed |
| Intermediate published-state violations | 0 observed |

These figures are counts from the particular deterministic latency schedule, not timing closure or a benchmark in milliseconds. They show that the scheduler waits for variable-latency transactions and preserves the state contract under tested backpressure.

### Scope

This adapter deliberately delays an existing small core; it is not a multi-cycle console CPU or memory controller. Only the 128-bit / 32-entry configuration is exercised in this experiment. Full-width checkpoint storage is not suitable for large console states without further work. The result validates a local transaction contract, which is a prerequisite for later hardware-oriented checkpoint storage and replay.
