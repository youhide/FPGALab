# 082 · 65C816 interrupt rollback — results

![Pending interrupt state and replay evidence](evidence.svg)

## Integration

A 160-bit system checkpoint retains the frame counter, CPU architecture
state and two pending event bits. Bits 159 and 158 retain NMI/IRQ;
bits 157:153 must be zero. The CPU's own checkpoint remains 128 bits,
with its reserved bits zeroed before restore. The event scheduler
clears pending events on CPU acceptance, not on speculative publication.

Each frame runs the original main routine and the selected handlers
using real byte bus requests. Native IRQ/NMI handlers use the bank-zero
stack, read vectors and execute RTI. The frame controller caps execution
at 32 instruction/event units. The journal admits up to 18 writes per
frame: two ordinary byte writes and up to eight byte writes for each
interrupt (including stack and counter updates). The existing
eight-page bounded history remains in place.

## Simulation evidence

Two independently simulated consoles receive speculative inputs and
late corrections. A separate golden fixture checks the expected
registers, pending flags, stack, counter and full RAM after replay.

| Check | Observed |
|---|---:|
| Forward frames per peer | 128 |
| Divergent groups repaired | 32 |
| Late corrections | 128 |
| Historical frame executions | 320 |
| RAM words compared | 131,072 |
| Publications | 384 |
| Golden IRQ / NMI | 64 / 63 |
| Speculative and replay IRQ / NMI | 128 / 126 |
| Journal writes (peer A / peer B) | 1,272 / 2,928 |
| Peak pooled pages | 7 |
| Refusals | 66 |
| Comparison mismatch | 0 |

The maximum observed page payload was 896 bytes (seven 128-byte pages).
It excludes metadata and registers and is workload-dependent, not a
general memory bound. Full copies of four 16 KiB RAM checkpoints would
require 64 KiB of RAM payload.

The fixture injected load failure and partial interrupt stack-write
failure. Each held the previously published event state; reset recovered
the CPU, RAM and scheduler. A corrupt reserved checkpoint bit was
rejected without publishing. The independent decode sweep checks all
16,777,216 byte addresses against the program, vector, and write gate
models.

## Structural mapping

| Cyclone V resource | Observed |
|---|---:|
| ALUTs | 3,848 |
| FFs | 1,816 |
| M10K | 17 |
| MLAB | 203 |

See [synthesis.json](synthesis.json). Structural mapping is not timing
closure or placement. No board was programmed.

## Boundaries

The fixture uses direct correction commands, not live UDP. External
asynchronous interrupt capture, complete console timing, other devices,
DMA and a commercial CPU workload are outside this experiment. The
result verifies the scheduler checkpoint contract for this synthetic
workload; it does not assert full 65C816 or SNES compatibility.
