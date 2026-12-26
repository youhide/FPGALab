# Study 001 · Cross-implementation determinism

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

A small, fixed-width integer state machine can be implemented independently in software and RTL, with identical canonical checkpoints for identical inputs.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64; Rust 1.103 nightly and Icarus Verilog 12.0.
- The Rust reference emits explicit operation/input/checkpoint/expected-state vectors.
- The SystemVerilog testbench applies those vectors to a clocked RTL machine and asserts exact equality of all 128 checkpoint bits after each transition.
- Directed states cover wall/paddle contacts, goals and counter wrap. A repeatable pseudorandom sequence drives 10,000 additional frame steps with hold and restore operations interspersed.
- Five Rust unit tests check canonical checkpoint validation, paddle behavior, collisions, bounded late-input replay and packet validation.
- A separate UDP test exchanges input packets between two loopback software peers for 600 frames; their final states are compared against a third reference run.

## Results — 2026-12-26

| Check | Result |
|---|---|
| Rust unit tests | 5 passed |
| RTL vs Rust transition vectors | 10,642 matched |
| Invalid RTL checkpoint restore | Rejected; state unchanged |
| Localhost UDP frame count | 600; all peers equal at completion |
| UDP input datagrams | 1,200 |

Final software UDP checkpoint: `0000000003000400172b302600000258`.

The simulation supports a common deterministic state contract for this experiment. It does not establish hardware timing, MiSTer compatibility, real-time input latency or a complete netplay protocol. See [study 002](../002-hybrid-link/RESULTS.md) for the live RTL/UDP experiment.
