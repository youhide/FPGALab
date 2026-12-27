# 093 · 65C816 opcode decoder and scheduler boundaries — results

![Complete opcode decoder matrix and scheduler checkpoint evidence](evidence.svg)

## Decoder coverage and constraints

| New opcode value | Verified path |
|---|---|
| 42 | Reserved WDM signature consumed, otherwise no modeled effect |
| 44 / 54 | MVP / MVN, one byte per native 16-bit-index boundary |
| CB | WAI, retained wait state and boundary interrupt wake |
| DB | STP, retained stopped state and reset/administrative restore |

The decoder covers all 256 byte values. The study intentionally
restricts block moves to native mode with 16-bit indices. Existing
restrictions on decimal arithmetic, bank-end word/pointer crossings,
emulation long calls/returns and indexed indirect control in nonzero
program banks remain. This is not a complete ISA conformance claim.
Clock-cycle timing, ABORT, external bus/pin behavior, asynchronous wake
timing and complete peripheral scheduling are not modeled.

Block move operands are destination then source bank. The CPU
captures one byte from source:X, stores it to destination:Y, adjusts
the full 16-bit accumulator count, increments or decrements both
indices, sets DBR to destination and returns PC to the instruction
until that count underflows. The checkpoint is taken only between
complete byte transfers, and accepted interrupts can nest between them.

The 128-bit CPU checkpoint assigns bit 121 to waiting and bit 122 to
stopped. Both cannot be set simultaneously; bits 127:123 remain
reserved zero. The 160-bit frame checkpoint retains pending NMI/IRQ
in bits 159:158 and stopped/waiting in 157:156, leaving bits 155:153
reserved zero. This preserves the original checkpoint size; earlier
fixtures that used those bits as reserved must not interpret a new
checkpoint with wait/stop flags set.

## Differential and actual-memory verification

The independent reference retains earlier cases and adds 5,120
targeted vectors (five encodings × eight E/M/X combinations × 128
cases), including wake masks, held states, interrupt acceptance,
wrap at FFFF, repetition and conservative restricted-mode rejection.
WDM 42 is no longer an unsupported-opcode trap in the mixed test.
A separate corpus coverage check confirms that every opcode value
has at least one actually exercised nonfault path, not merely an entry
in a decoder table.

| Check | Observed |
|---|---:|
| Distinct vectors | 378,848 |
| Opcode fetch values / nonfault paths in corpus | 256 / 256 |
| Executions (two bus-wait schedules) | 757,696 |
| Accepted reads | 2,183,510 |
| Accepted writes | 258,376 |
| Stalled cycles with restore refused | 4,884,647 |
| Total checked bus cycles | 7,326,533 |
| IRQ / NMI / masked IRQ boundary checks | 5,280 / 17,280 / 5,280 |
| Zero-bus held steps | 2,560 |
| Architectural state or bus trace mismatches | 0 |

A real byte-memory program exercises forward/reverse block moves
including source address wrap, an NMI between moved bytes, RTI
return to the repeating instruction and restore/replay from the
middle of the move. The test observes 12 actual move writes.
It verifies WAI hold, masked-IRQ wake, NMI wake, STP hold despite
interrupts, administrative restoration of wait/stop, reset clearing
stop and WDM signature consumption. A separate frame-adapter test
round-trips wait/stop and pending IRQ/NMI independently through the
composite checkpoint and rejects reserved bits.

The unchanged game-like program from 090 passes with the expanded
CPU and checkpoint adapter: 128 direct corrections, 131,072 RAM
comparisons, read/partial-write/corrupt-pointer quarantine, and
both network seeds with an additional 131,072 RAM comparisons.
This compatibility program does not contain WAI/STP/block moves,
so these tests do not establish a full game-time scheduler for
those instructions.

## Structural mapping

| Cyclone V event-aware CPU | 092 | 093 |
|---|---:|---:|
| ALUTs | 3,060 | 3,250 |
| FFs | 333 | 310 |

See [synthesis.json](synthesis.json). The mapped counts reflect the
tool's optimization of each design; they are not physical timing or
placement results.

## Pre-hardware qualification boundary

The full default regression through study 089 ran all 83 available
test entry points successfully. Studies 090–093 additionally pass
their own entry points, including actual UDP and the isolated RMW
diagnostic. The latest routed diagnostic is the study 091 console
(53.93 MHz modeled with reproducible candidate files); this is **not**
a full official board-framework build of the newly expanded CPU.
The official MiSTer fitting/clock/IO flow remains unqualified.
See the [vendor handoff](../080-vendor-build-handoff/README.md) and
[offline qualification audit](../050-offline-qualification/RESULTS.md).

A complete SNES-compatible system still requires the exact restricted
ISA semantics, cycle timing, memory map, PPU/APU and peripheral
integration. Do not load any of the isolated diagnostic candidates
on physical hardware on the basis of these results. The repository
contains source and evidence, not a consumer bitstream.
