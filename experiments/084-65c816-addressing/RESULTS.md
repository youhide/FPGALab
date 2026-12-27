# 084 · 65C816 register transfers and addressing — results

![Register widths and effective-address evidence](evidence.svg)

## Instruction coverage

| New paths | Count |
|---|---:|
| TAX/TAY/TXA/TYA/TXY/TYX/TSX/TXS/TCS/TSC/TCD/TDC/XBA, accumulator INC/DEC | 15 |
| Direct and direct indexed loads/stores and STZ | 14 |
| Absolute/absolute indexed/long indexed load and store paths | 14 |
| Total new paths | 43 |
| Implemented opcode paths including previous studies | 100 |

The transfer destination selects the applicable width. TCD, TDC and TSC
always operate on the full 16-bit value, TCS/TXS enforce the emulation
stack-page invariant and do not change flags, and XBA updates N/Z from
the new low byte. Accumulator-width operations retain the high byte of
A in eight-bit mode. Index-width operations zero-extend eight-bit
register results.

The direct-page address uses D plus the operand and any index, reduced
to bank zero. When E is set and D is page aligned, the low-byte result
wraps within that page. Absolute/long indexed operations carry across
banks within the 24-bit address space. The reserved high-byte boundary
trap is applied using the instruction's actual memory width.

## Differential and actual-memory verification

The same independently implemented Rust/RTL differential fixture from
081 retains 175,072 prior vectors including exhaustive binary subtraction
and boundary interrupts. It adds 44,032 targeted vectors (43 encodings ×
eight E/M/X combinations × 128 cases). Edge cases include aligned and
unaligned direct pages, page and bank carry, 24-bit overflow, all-zero
and all-one register values, and width-dependent bank-end rejection.
The E-mode combinations are normalized to legal state before execution.

| Check | Observed |
|---|---:|
| Distinct generated vectors | 219,104 |
| Executions, two bus-wait schedules | 438,208 |
| Accepted reads | 934,680 |
| Accepted writes | 145,476 |
| Stalled cycles with restore refused | 2,160,251 |
| Total checked bus cycles | 3,240,407 |
| IRQ / NMI / masked IRQ boundary checks | 4,000 / 16,000 / 4,000 |
| State or bus trace mismatches | 0 |

An independent actual-memory program sets D, changes indices, writes
and reads a native direct-indexed address, carries across banks with
long and absolute indexed addressing, clears a full word using STZ,
and transfers registers through the stack pointer. A second emulation
program validates aligned-page wrapping and XBA. Both replay from
the same CPU and memory state under two wait schedules. Fourteen
actual RAM-byte writes are checked, including exact write addresses and
untouched neighboring bytes.

The unchanged interrupt test verifies nested BRK/NMI, COP/IRQ/RTI
and emulation stack wrap (44 actual stack-byte writes). The 082
integrated console passes with the new CPU: 32 divergent groups
repaired, 128 corrections, 320 historical frames, 131,072 RAM-word
comparisons and fault quarantine. It is a compatibility regression,
not yet an integration of the new opcodes into the frame's program.

## Structural synthesis

| Cyclone V event-aware CPU | 081 | 084 |
|---|---:|---:|
| ALUTs | 1,405 | 1,888 |
| FFs | 312 | 312 |

See [synthesis.json](synthesis.json). There is no physical placement,
timing closure or board-programming claim. Decimal arithmetic, indirect
addressing, several other instructions and complete CPU/peripheral
timing remain outside this study.
