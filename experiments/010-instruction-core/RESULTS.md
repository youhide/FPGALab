# Study 010 · Instruction execution with hybrid rollback

![Measured results from the documented experiment](results-evidence.svg)

## Hypothesis

The hybrid register/RAM checkpoint design can support a clocked instruction-executing machine with variable-latency loads, intercepted stores, conditional control flow and frame boundaries, when the full architecturally visible register state and RAM are restored together.

## Method

![Experiment architecture](architecture.svg)

- Linux x86-64, Rust 1.103 nightly and Icarus Verilog 12.0.
- Implement an original 9-opcode, four-register instruction core in SystemVerilog with a 16 KiB RAM address space; separately implement a software interpreter in Rust.
- The fixed 18-word program alternates routines with loads, stores, ADD/ADDI, XOR, external input, conditional and unconditional branches, and explicit yields. The timer counts instructions, not memory latency. Initial RAM words use a known deterministic pattern.
- The Rust oracle executes from reset with the complete corrected input history, emitting register and RAM snapshots for directed and repeatable pseudo-random advance/correction commands. The RTL simulation runs the same program with the hybrid rollback controller and variable-latency RAM model and compares the entire 256-bit register state and all 4,096 live memory words after every command.
- Reject invalid rewinds. Inject an error into a CPU load and assert no advanced frame is published.
- Separate arbiter test: simultaneously exercise a read-only CPU master and a writing master, hold responses under backpressure, verify exact response ownership and data, bound outstanding transactions to one, and inspect every written word.

## Results — 2026-12-26

| Measure | Result |
|---|---:|
| Host command vectors, including reset/rejections | 75 |
| Exact full-register checkpoint comparisons | 75 |
| Exact RAM word comparisons | 307,200 |
| RAM bytes checked across complete-state comparisons | 1,228,800 |
| Accepted CPU load requests (including injected fault) | 128 |
| Undo-log word writes | 4,064 |
| Contended-arbiter transactions | 80 |
| Simultaneous competing request cycles | 134 |
| CPU load error quarantined before frame publication | Passed |
| Arbiter response ownership and backpressure | Passed |

The independently generated Rust snapshots agree with the RTL implementation at each tested host command. RAM comparisons include unmodified words, so they check for unintended memory changes as well as touched addresses.

## Interpretation

The experiment supports using a real instruction fetch/decode/execute loop with the hybrid state contract. It also supports a serialized shared-memory arbiter under the tested contention pattern. It does not establish compatibility with an existing ISA or console, full multi-master DMA checkpoint coverage, instruction-level historical snapshots, physical FPGA timing, or real-time game performance. The program is original and small; a future target requires a richer processor/peripheral model and independent compatibility tests.
