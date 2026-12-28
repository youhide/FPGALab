# 096 · 65C816 data-address boundaries — results

![Bank-zero wrapping, 24-bit progression and measured boundary verification](evidence.svg)

## Address policy

| Operand path | Next-byte address behavior |
|---|---|
| Direct and direct indexed | 16-bit bank-zero wrap |
| Unindirected stack-relative | 16-bit bank-zero wrap |
| Absolute, long and indirect data | 24-bit progression, including FF:FFFF → 00:0000 |
| Data pointer in bank zero | 16-bit wrap, or existing aligned emulation page wrap where appropriate |
| Unaligned emulation (dp,X) pointer at xxFF | Explicit refusal pending resolution of incompatible reference evidence |

The WDC datasheet identifies hardwired bank-zero addressing and
contiguous 24-bit data addressing separately. The local reference
models them via modulo arithmetic; the RTL's shared high-byte
address function uses the decoded addressing mode. This applies
to both reads and writes, including high-then-low native 16-bit RMW.

## Verification

| Local differential check | Observed |
|---|---:|
| Distinct vectors | 65,536 |
| Executions under two bus-wait schedules | 131,072 |
| Reads / writes | 496,640 / 89,088 |
| Rejected in-flight restore cycles | 1,171,455 |
| Total checked bus cycles | 1,757,183 |
| Unexpected mismatch | 0 |

A directed mutable RAM test distinguishes 00:FFFF→00:0000 from
00:FFFF→01:0000 and FF:FFFF→00:0000. It executes direct, absolute,
long and stack-relative loads, then direct, absolute and long stores
plus INC direct at the bank end. Sixteen actual writes across two
restore schedules include the RMW high-byte-first sequence.
The separate indirect test now writes through a long pointer at
00:FFFF wrapping to 00:0000/00:0001; 32 actual writes and the one
remaining disputed case are verified. Other directed tests pass.

## External corpus and explicit disagreement

Twelve pinned files at `307c63f5673c8c6b861c52f71ddb89212a227480`
contain 120,000 cases; normalize only initial emulation S
(49,802 rows), replay external meaningful accesses against sparse
RAM and compare external final memory. Null/dummy cycles are not
an RTL timing requirement.

The external `a1.e.json` uses a linear high-pointer-byte increment
in all 28 rows with an unaligned D and computed pointer ending
in FF. The Altirra hardware reference description instead states
the pointer high byte wraps within the computed page in that
case. These are not reported as matched architectural states.
For those exact 28 rows, the RTL test explicitly expects two
instruction fetches, PC advancement by two and a fault before
any pointer read or data operation. The other 119,972 rows match
the external final state and substantive transactions.

| External verification | Observed |
|---|---:|
| Architecturally matched rows | 119,972 |
| Deliberate disputed-edge refusals | 28 |
| Executions including refusal checks, two schedules | 240,000 |
| Accepted reads / writes | 1,160,328 / 80,000 |
| Rejected in-flight restore cycles | 2,480,711 |
| Unexpected mismatch | 0 |

Independent external pointer-bank boundary cases supplement
the local targeted data-bank crossings. The random external
corpus did not contain a word operand crossing FFFF for the
selected direct/absolute/long/stack loads; those boundaries are
tested independently by original targeted reference vectors
and the actual RAM test.

## Regression and synthesis

Both live Study 090 UDP rollback scenarios converge (77 total
corrections, 195 drops, 196 duplicates and 751 reorderings).
The existing integrated fixture passes 128 corrections, 320
historical frames and 131,072 RAM word checks.

Yosys Cyclone V mapping: 3,421 ALUTs, 310 FFs (+16 ALUTs vs 095);
structural mapping only, not timing. Remaining explicit ISA
restrictions: the disputed emulation (dp,X) edge, emulation and
8-bit-index block move modes, instruction-cycle/pin behavior,
ABORT and complete console peripheral scheduling. No physical
qualification or programming.
