# 088 · 65C816 memory ALU matrix — results

![Shared addressing and memory arithmetic verification](evidence.svg)

## Shared operation/address decode

Six operation families receive operands through the existing 14-mode
non-immediate data acquisition matrix: direct and indexed, absolute
and indexed, long and long indexed, direct indirect variants, and
stack relative variants. The effective-address path uses the same
mode interpretation as LDA; the ALU operation selects a separate
immediate-equivalent internal function. The data bus remains read-only
for all six families. CMP changes comparison flags without modifying A.

| Opcode-path coverage | Count |
|---|---:|
| Previously implemented | 114 |
| New memory ALU paths | 6 × 14 = 84 |
| Implemented encoding paths | 198 / 256 |

This is encoding coverage for an instruction-level subset, not full
semantic or cycle-accurate ISA conformance. Decimal ADC/SBC and the
documented conservative addressing boundaries still trap.

## Independent differential and program verification

The Rust reference models operand acquisition by obtaining the
already-tested LDA's read trace, then calculates the ALU result and
flags from the original state. Its arithmetic uses independent signed
and unsigned integer expressions. It does not derive results from RTL.

The generator extends the prior 233,440 cases by 86,016 targeted
memory-ALU cases (84 opcodes × eight E/M/X combinations × 128 cases,
normalized in emulation). It balances binary/decimal mode and carry,
page/bank boundaries, pointers and register widths. A previously
unsupported opcode FF is now an implemented long-indexed SBC path;
its expected behavior is updated in the prior mixed cases.

| Check | Observed |
|---|---:|
| Distinct vectors | 319,456 |
| Executions (two bus-wait schedules) | 638,912 |
| Accepted reads | 1,811,212 |
| Accepted writes (prior store/stack instructions) | 158,884 |
| Restore attempts refused during stalls | 3,940,098 |
| Total checked bus cycles | 5,910,194 |
| IRQ / NMI / masked IRQ boundary checks | 4,000 / 16,000 / 4,000 |
| State or bus trace mismatch | 0 |

An original actual-memory program executes all six operations,
including bank carry, direct and indirect data, accumulator comparison,
native and emulation flags and decimal rejection. The test fails on any
memory write and replays twice under different stalls. Previous direct,
indirect and interrupt actual-memory programs pass unchanged. The
086 mutable-pointer console also passes after substitution of the new
CPU: 128 late corrections, 131,072 RAM comparisons, and rejection of
a corrupted indirect store target. That is a compatibility regression;
the frame program does not yet exercise the new memory ALU family.

## Structural mapping

| Cyclone V event-aware CPU | 085 | 088 |
|---|---:|---:|
| ALUTs | 2,248 | 2,315 |
| FFs | 331 | 332 |

Adding 84 encodings increased the structural count by 67 ALUTs (~3.0%)
and one FF. This is a resource observation with this synthesis tool,
not a timing result or a silicon measurement. See
[synthesis.json](synthesis.json). No board was programmed.
