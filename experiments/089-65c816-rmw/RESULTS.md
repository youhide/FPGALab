# 089 · 65C816 read-modify-write and memory tests — results

![Shared read-modify-write path](evidence.svg)

## New paths

| Group | New encodings |
|---|---:|
| Accumulator ASL/ROL/LSR/ROR | 4 |
| Memory ASL/ROL/LSR/ROR/INC/DEC, four modes each | 24 |
| TSB/TRB, direct and absolute | 4 |
| BIT memory, four modes | 4 |
| CPX/CPY, direct and absolute | 4 |
| Total | 40 |
| Implemented opcode encodings including previous paths | 238 / 256 |

Operand acquisition uses the shared direct/absolute address decoder.
Memory BIT changes N/V from the operand and Z from the accumulator
mask; TSB/TRB only change Z and write the result. CPX/CPY select X
width independently of the accumulator width. Shifts and rotates
restrict the input to the active width before applying carry; an
8-bit accumulator operation preserves B. The abstract 16-bit RMW
sequence accepts both input bytes, then writes the high result byte
followed by the low result byte. The memory-lock signal, dummy write
cycles and exact pin timings are intentionally not represented.

## Differential and actual-memory verification

The independent Rust reference constructs the address trace using a
previously verified load mode, with the appropriate operand width,
then independently evaluates the operation and resulting memory
transactions and flags. The previous 319,456 generated cases are
extended by 40,960 targeted vectors (40 paths × eight E/M/X
combinations × 128 cases, normalized in emulation). They balance
carry and exercise zero, all-one, sign and adjacent sign-bit inputs,
page/bank address edges and width changes.

| Check | Observed |
|---|---:|
| Distinct vectors | 360,416 |
| Executions (two wait schedules) | 720,832 |
| Accepted reads | 2,089,752 |
| Accepted writes | 225,868 |
| Stalled cycles with restore refused | 4,631,991 |
| Total checked bus cycles | 6,947,611 |
| IRQ / NMI / masked IRQ boundaries | 4,000 / 16,000 / 4,000 |
| Byte trace or architectural state mismatch | 0 |

The actual-memory fixture performs native accumulator shifts, memory
shifts/rotate, INC/DEC, BIT, TSB/TRB and CPX/CPY. It asserts exact RAM
word contents after modifications, high-before-low result writes, and
that restore is refused while a write is in flight. Emulation ROR
checks aligned direct-page wrap, carry and the untouched adjacent byte.
Across two replays 34 actual writes are observed.

The 086 pointer rollback fixture remains the integrated compatibility
regression. It verifies 128 input corrections, 131,072 RAM words, and
quarantines read, partial-write and invalid pointer failures. It does
not yet run the new memory modifications as frame instructions.

## Structural mapping

| Cyclone V event-aware CPU | 088 | 089 |
|---|---:|---:|
| ALUTs | 2,315 | 2,759 |
| FFs | 332 | 333 |

See [synthesis.json](synthesis.json). The architecture checkpoint
continues to be 128 bits; in-flight state is fenced from restore.
This structural mapping is not placement or physical qualification.
The decimal arithmetic, conservative bank-end restrictions, remaining
stack/control instructions, block moves and wait/stop controls remain
outside the verified subset.
