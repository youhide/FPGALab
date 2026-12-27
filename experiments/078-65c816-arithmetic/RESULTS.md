# 078 · 65C816 arithmetic and conditional control flow — results

![Exhaustive subtraction verification and mapping](evidence.svg)

## Differential verification

The reference emits every binary 8-bit SBC operand pair and both
carry-in values (256 × 256 × 2). Another 28,000 deterministic mixed
vectors exercise all 54 implemented opcode encoding paths, including
native 16-bit arithmetic, flag changes, conditional branch decisions,
banked PC wrap, stack transfers and explicitly unsupported operations.
Each starts from a canonical checkpoint and is run twice under
different byte-bus wait schedules.

| Check | Observed |
|---|---:|
| Exhaustive binary 8-bit SBC vectors | 131,072 |
| Mixed instruction vectors | 28,000 |
| Total instruction executions (two schedules) | 318,144 |
| Explicit traps in the vector set | 1,878 |
| Accepted byte reads | 637,806 |
| Accepted byte writes | 11,496 |
| Busy restore attempts rejected during stalls | 1,298,540 |
| Total checked bus cycles | 1,947,842 |
| Checkpoint or bus divergence | 0 |

The earlier 076 vector suite was also rerun against the new RTL:
44,000 additional instruction executions and 307,956 bus cycles
agreed. The actual-memory banked-call program still verifies exact
stack bytes and emulation page wrap.

## Integration boundary

The unmodified 077 nested-call rollback fixture was compiled with
078's CPU instead of 076's CPU. It passed 128 forward frames per peer,
128 late corrections, 320 replayed historical frames, 32 genuinely
divergent speculative groups and 131,072 exact RAM-word comparisons.
All 7,488 journal writes, the eight-page peak, and the existing
fault-quarantine/reset checks retained their expected behavior.
This is a compatibility regression, not a claim that the new
arithmetic instructions themselves were used by that rollback program.

## Structural mapping (Cyclone V)

| CPU only | 076 | 078 |
|---|---:|---:|
| ALUT cells | 1,077 | 1,334 |
| Flip-flops | 253 | 253 |

See [synthesis.json](synthesis.json) for the mapped cell breakdown.
These are Yosys structural mapping results, not placed-and-routed
timing or electrical validation. Decimal arithmetic, interrupt
delivery, many addressing modes, cycle accuracy and real hardware
remain outside this study.
