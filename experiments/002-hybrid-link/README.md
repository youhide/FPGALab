# Experiment 002 · Hybrid Link

**Question:** Can a Rust software peer and an independently simulated SystemVerilog circuit stay in exact lockstep over an unreliable packet link?

![Hybrid Link experiment architecture](architecture.svg)

Instead of precomputing the RTL input trace, this experiment runs the circuit interactively in a separate Icarus Verilog process. The Rust host drives its clocked frame-step interface through a simulation-only standard input/output bridge. A real UDP relay on localhost sits between that peer and an independent Rust model.

The relay intentionally drops, delays, duplicates and reorders datagrams. Both peers exchange their inputs and checkpoints, verify agreement before each tick, and advance only when the corresponding remote input is available. Each message carries the previous frame's input and checkpoint to tolerate a peer moving one tick ahead.

## Reproduce on Linux

Requires the tools from [experiment 001](../001-frame-sync) and GNU coreutils (`timeout`).

```sh
cd experiments/002-hybrid-link
bash test.sh
```

The script builds the simulation bridge and runs a packet validation test and a 240-frame hybrid session. It checks all 241 checkpoints (including frame zero) against each other and an independent reference run. It also fails unless actual packet loss, delayed forwarding, duplication and out-of-order delivery occurred.

[Read the study and measured results →](RESULTS.md)

## Mechanism

- The link uses 51-byte versioned UDP datagrams containing session ID, player, frame, current/previous input and two 128-bit canonical checkpoints.
- A peer repeats the same current input after a 4 ms retry interval if it has not received the remote input. An unrelated or stale packet is ignored. On a valid peer one frame ahead, the previous input completes the local current frame.
- Both peers compare exact checkpoint values (not merely hashes). A mismatch aborts the experiment. A missing peer fails within a bounded retry deadline.
- The simulation bridge accepts reset, tick and restore commands and emits the circuit checkpoint. Only the tick/reset path is used during the network trial; restore was validated separately in experiment 001.
- The test harness uses a local atomic flag only for test completion, not to exchange inputs. A real remote protocol needs a proper reliable closing handshake.

This is **lockstep**, not rollback. Neither peer predicts an input or transmits rendered video. The software rollback model remains in experiment 001; extending that to live hardware is a separate research question.

## Scope and limitations

This runs wholly on Linux. The transport is a localhost-only laboratory protocol. Session identifiers are not credentials, checkpoints are transmitted at full size for diagnostic clarity, and there is no internet-facing service, cryptographic protection, matchmaking or NAT traversal. No real-time pacing or input-to-display latency result is implied. A future FPGA deployment needs independently verified CDC, hardware timing and a board adapter.
