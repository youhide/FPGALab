# 090 · 65C816 memory ALU netplay — results

![Input-only UDP and memory ALU rollback evidence](evidence.svg)

## Integrated execution

The frame program sets D, chooses and writes a mutable pointer,
loads the input into A, adds the target operand using ADC (dp),
stores the result using STA (dp), and increments a distinct
16-bit memory counter with INC dp. The wide RMW writes are journaled.
INX and BRA finish the frame. The separate IRQ/NMI handlers advance
the event counter and use the real stack.

The write mask now allows a fifth two-byte word at 2010; all five
words remain in the same application page. The stack remains the
second admitted page. Per-frame write limit is 22 transactions
(six main writes plus eight per accepted event). The two-page
contract and four-frame history remain bounded. The decode model
compares all 16,777,216 addresses.

| Direct-correction fixture | Observed |
|---|---:|
| Forward frames per peer | 128 |
| Divergent groups repaired | 32 |
| Late corrections | 128 |
| Historical frames | 320 |
| RAM word comparisons | 131,072 |
| Publications | 384 |
| Golden/predicted journal writes | 1,776 / 4,704 |
| Peak pooled pages | 7 |
| Rejections | 66 |
| Mismatches | 0 |

The existing load-failure, partial-stack-write, corrupted checkpoint
and unauthorized pointer-target tests still pass. The RMW memory
counter is part of the same state restoration and full RAM comparison.

## Independently paced UDP test

Two separate Icarus processes host the real RTL console, not a
behavioral substitute. Their host loops choose different step
intervals and exchange local input-only packets, acknowledging the
cumulative input sequence. Unacknowledged inputs are retransmitted,
duplicates are suppressed, and the lead cannot exceed four frames.
Each peer snapshots its own state when the local confirmation
boundary is reached; there is no global step or snapshot barrier.
The test harness checks a separate mathematical oracle and all
4,096 RAM words at each of eight boundaries per peer.

The relay uses localhost only, applies jitter (4–34 ms per relay
delivery), 18% probabilistic drop and 20% probabilistic duplication.
Delivery order is measured separately. A deliberately wrong-session
packet sent by the relay is rejected by each peer. These are
test-fixture checks, not Internet authentication or security claims.

| Measurement | Seed 90 | Seed 190 |
|---|---:|---:|
| Frames per peer | 32 | 32 |
| Drops | 98 | 97 |
| Duplicated source packets | 100 | 93 |
| Reordered relay deliveries | 370 | 389 |
| Corrected frames (both peers) | 41 | 40 |
| Historical frame executions | 71 | 69 |
| RAM words compared (both peers) | 65,536 | 65,536 |
| Max confirmation-boundary skew (ms) | 52.9 | 66.1 |
| Max speculation window | 4 | 4 |
| Mismatches | 0 | 0 |

See [measured-run.json](measured-run.json). Scheduling affects the
packet counts and timing; fresh test runs must satisfy the correctness
gates, not reproduce identical wall-clock counts. No intermediate
speculative state is published by the RTL command adapter.

## Limits

This is an original bounded game-like frame program, not full SNES
compatibility or production Internet netplay. Memory and CPU state
are captured only by the local test harness for verification, not
sent over UDP. No board is programmed; timing closure/electrical
qualification and additional ISA/peripheral coverage remain separate.

Structural mapping of the integrated console: 5,177 ALUTs, 1,837 FFs,
17 M10K and 203 MLAB (see [synthesis.json](synthesis.json)).
These are structural resources, not a routed or physical frequency.

A second run through the complete experiment entry point also passed
both seeds, with 83 total corrections, 180 drops and 131,072 full-RAM
word comparisons. The observed scheduling counts varied as expected.
