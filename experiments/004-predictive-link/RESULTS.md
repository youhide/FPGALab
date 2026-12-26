# Study 004 · Predictive RTL/software convergence

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

Combining independent deterministic execution, bounded checkpoint/replay and frame-numbered inputs should permit the peers to advance before receiving remote commands, revise wrong predictions and converge after confirmation.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Rust 1.103 nightly, Icarus Verilog 12.0.
- One Rust timeline, one live `vvp` process running the experiment 003 rollback controller, and a third non-networked reference model with the true input sequence.
- Advance each peer for 360 frames. Predict the remote input with its last contiguously confirmed mask. Each delivered input is decoded from an actual UDP datagram, and corrections are executed by the corresponding software or RTL engine.
- The controlled harness schedules the latest six local inputs per peer each logical round. Using a sequence index plus a run-specific offset, discard every fifth scheduled datagram; delay all other datagrams between one and seven rounds; schedule an extra duplicate delivery for every ninth non-dropped datagram. This is synthetic fault injection before socket send, not measured Internet loss.
- Every 60 frames, hold the test at a confirmation barrier, drain/retransmit until both peers have received every required input, then compare their full current checkpoint to the independent reference. Six barriers per run. A missed deadline or prediction-window exhaustion fails rather than silently skipping confirmation.
- Unit tests check refusal to exceed the 32-frame prediction window, idempotent duplicate handling, conflicting duplicate rejection and rejection of invalid sessions, players or future frames.

## Results — 2026-12-26

| Fault offset | Frames | Confirmed barriers | Speculative disagreements | Rust corrections | RTL corrections | Dropped before send | UDP deliveries | Out-of-order deliveries | Result |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 0 | 360 | 6 | 328 | 177 | 240 | 918 | 4,037 | 3,316 | PASS |
| 11 | 360 | 6 | 321 | 178 | 226 | 913 | 4,016 | 3,366 | PASS |
| 29 | 360 | 6 | 326 | 181 | 231 | 916 | 4,024 | 3,368 | PASS |
| **Total** | **1,080** | **18** | **975** | **536** | **697** | **2,747** | **12,077** | **10,050** | **3/3** |

Supplementary counters:

| Fault offset | Scheduled | Non-dropped delayed | Duplicates scheduled | Max Rust depth | Max RTL depth | Max RTL command edges |
|---:|---:|---:|---:|---:|---:|---:|
| 0 | 4,590 | 3,672 | 408 | 7 | 6 | 15 |
| 11 | 4,566 | 3,653 | 406 | 6 | 6 | 15 |
| 29 | 4,578 | 3,662 | 406 | 6 | 6 | 15 |

The scheduling counters are not mutually exclusive: all non-dropped sends are delayed, duplicates are extra scheduled deliveries, and a packet that arrives older than the greatest frame previously delivered from its sender is counted as out of order. Some redundant packets can still be pending when a run completes.

All three final checkpoints were `000000000200020362761c3600000168`. Both unit tests passed.

## Interpretation

Temporary disagreement is expected in a speculative session. All 18 confirmed barriers matched the independent reference exactly. The hardware-model participant executed rollback inside the RTL controller, rather than outsourcing replay to the Rust host.

This supports the predictive architecture under the chosen logical-round fault patterns. It does **not** show real-time recoverability, guaranteed convergence across arbitrary network faults, physical clock performance or universal game compatibility. The test intentionally uses full trace instrumentation and redundant transmission, and the schedule controls both peers; future work needs independent peer clocks, proper acknowledgment ranges, rejection of hostile inputs, a bounded network protocol, realistic core operation latencies, and a continuous output path.
