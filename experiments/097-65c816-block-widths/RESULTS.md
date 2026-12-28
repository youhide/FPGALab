# 097 · 65C816 block moves in every index width — results

![Block-move width and whole-transfer verification](evidence.svg)

## New semantics

- Native 8-bit-index and emulation MVN/MVP no longer trap.
- X/Y increment or decrement at the selected width while the
  16-bit accumulator count, destination DBR and repeat-PC advance
  independently. The CPU exposes a checkpoint after each byte.
- PLB in emulation uses full intermediate S for the read and
  reimposes page one on completion. Ordinary narrow stack
  operations and hardware interrupt paths retain their own policies.

| Local differential check | Observed |
|---|---:|
| Distinct vectors (MVN, MVP, PLB) | 24,576 |
| Executions under two bus-wait schedules | 49,152 |
| Reads / writes | 163,840 / 32,768 |
| Stalled cycles rejecting restore | 393,213 |
| Total checked bus cycles | 589,821 |
| Unexpected mismatch | 0 |

The existing actual-memory native transfer test retains checkpoint
restore and NMI between bytes. New directed MVN cases wrap X/Y
from FF to 00 while a full-width count decrements from 0100
to 00FF and 00FE. Emulation MVP wraps in the reverse direction;
16 total actual move writes verified. A directed PLB reads page
two while returning S to page one. Other directed CPU/control/
address and composite-state tests pass.

## Complete external transfer programs

Four pinned data files (`44.e/n.json`, `54.e/n.json`) have 100
full transfer programs each. Unlike ordinary single-step data,
these describe complete repeated-byte sequences. The converter
checks all external reads against a sparse mutable RAM map,
applies every write, and verifies that the complete resulting map
equals the external final RAM. The RTL then restores once per
program and runs every byte boundary consecutively, checking
the exact meaningful accesses, the count, repeating PC and
complete final checkpoint. Each whole program is replayed under
a second independent bus-wait schedule.

| External block-move check | Observed |
|---|---:|
| Complete distinct transfer programs | 400 |
| 8-bit-index programs | 304 |
| 8-bit-index wrap programs | 280 |
| Maximum complete transfer | 1,000 bytes |
| Complete executions (two schedules) | 800 |
| Moved-byte boundaries | 402,522 |
| Accepted reads / writes | 1,610,088 / 402,522 |
| Busy restore refusals | 3,018,934 |
| External dummy cycles excluded before replay | 402,522 |
| Final-state or meaningful-transaction mismatches | 0 |

The fifth pinned file `ab.e.json` contributes 10,000 PLB
architectural states. Initial emulation S high byte is normalized
for 9,958 rows; final states are unchanged. The corpus includes
37 extended page-two PLB reads. All 20,000 executions under two
wait schedules pass (40,000 reads, 80,000 busy restore refusals).

## Integrated regression and synthesis

The existing frame workload passes 128 corrections, 320 historical
frames and 131,072 RAM words. Both impaired live UDP sessions
converge (79 total corrections, 199 drops, 198 duplicates and
745 reorderings). Their program does not use block moves; this
is compatibility evidence.

Cyclone V structural mapping: 3,327 ALUTs and 310 FFs, 94 fewer
ALUTs than 096 and unchanged register count. This is not timed
or physical qualification.

One previously disputed emulation (dp,X) unaligned page-end case
remains refused. Exact cycle and pin behavior, asynchronous ABORT,
timing of interrupt sampling and complete console peripheral
scheduling remain out of scope; no full ISA/console conformance
or real hardware claim is made.
