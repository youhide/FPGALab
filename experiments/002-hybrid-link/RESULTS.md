# Study 002 · Hybrid deterministic execution over impaired UDP

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

Two independently implemented deterministic state machines can reach the same frame state over an unreliable packet link by accepting inputs for an explicit frame number and gating progression until both inputs are available.

## Method

![Experiment architecture](architecture.svg)

- Host: Linux x86-64, Rust 1.103 nightly and Icarus Verilog 12.0.
- Two real UDP loopback sockets communicate through a third UDP socket acting as a relay.
- One peer runs the Rust state machine. The other drives a separate `vvp` process executing the SystemVerilog rally circuit.
- Two fixed input sequences are generated independently by the peers. Each peer sends only its own input and diagnostic checkpoints.
- Every seventh datagram arriving at the relay is dropped. Among remaining datagrams, every fifth is delayed by 9 ms; every eleventh is forwarded again as a duplicate. Counts therefore depend on actual thread scheduling and retransmission counts.
- A forwarded datagram is counted as out of order if its frame is older than the highest previously forwarded frame for that source. Duplicates and reordered counts can overlap.
- Each run compares the complete sequence of 241 canonical checkpoints (reset plus 240 frames) across the two peers and a third, local expected run.
- A test rejects malformed packets. Retry deadlines bound failure, and the shell test bounds the entire process.

## Results — 2026-12-26

Five consecutive completed runs with the same final state:

| Run | Frames | Received by relay | Dropped | Delayed | Duplicated | Out of order | Result |
|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | 240 | 715 | 102 | 123 | 56 | 99 | PASS |
| 2 | 240 | 713 | 101 | 122 | 55 | 97 | PASS |
| 3 | 240 | 708 | 101 | 121 | 55 | 89 | PASS |
| 4 | 240 | 706 | 100 | 121 | 55 | 98 | PASS |
| 5 | 240 | 712 | 101 | 122 | 55 | 81 | PASS |
| **Total** | **1,200** | **3,554** | **505** | **609** | **276** | **464** | **5/5** |

Final 128-bit checkpoint in all runs: `0000000001000101639f181e000000f0`.

**Interpretation:** the result supports the lockstep architecture for this small rally state machine and this tested local fault pattern. The network path genuinely carries datagrams and one participant genuinely executes RTL in a simulator. No timing, throughput, physical board or arbitrary-game compatibility conclusion is justified.

## Next research questions

1. Can a fixed-capacity checkpoint buffer and a replay controller be implemented in RTL with bounded latency?
2. Can a peer recover over bounded packet loss without sharing completion state with its counterpart?
3. How do input delay, replay and frame pacing interact when driving a continuous video renderer?
4. How does the design behave over physical Ethernet with independent host clocks and an actual FPGA fabric?
