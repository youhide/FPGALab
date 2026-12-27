# 086 · 65C816 mutable-pointer rollback — results

![Indirect address and rollback evidence](evidence.svg)

## Program and memory contract

The main routine executes CLI, loads D=2000, stores either 2008 or 200C
at 2004 according to the remote input, fetches the selected word
through an actual indirect instruction, adds the input, and stores
through the pointer. INX, SEI, and BRA complete the frame. Pending
interrupts scheduled by the previous frame use the CPU's native
entry/return path and update the separate counter at 2000.

The write admission filter accepts only stack addresses 0180–01FF
and the low two bytes of four application words at 2000, 2004, 2008
and 200C. The immutable program, vectors and two-page mutation
contract are independently checked over all 16,777,216 addresses.
The journal's per-frame limit becomes 20 byte-store transactions
(four routine writes plus up to eight per event). The same eight-page
history pool and four-frame lead limit are retained.

## Differential rollback evidence

The reference fixture uses arithmetic counters and expected pointer
values, not a second copy of the CPU algorithm. Each frame verifies
the selected target, independent event counter, pointer word, actual
saved stack data and published checkpoint. Each four-frame group
starts with predicted remote input zero and corrects all four inputs
to the known sequence 0, 2, 1, 3; the last pending event bits, pointer
value and alternate target genuinely diverge before correction.

| Check | Observed |
|---|---:|
| Forward frames per peer | 128 |
| Divergent pointer/target/event groups repaired | 32 |
| Late corrections | 128 |
| Historical frame executions | 320 |
| RAM words compared | 131,072 |
| Published results | 384 |
| Golden IRQ / NMI acceptances | 63 / 63 |
| Speculative/replay IRQ / NMI acceptances | 126 / 126 |
| Journal writes (golden / predicted) | 1,520 / 3,808 |
| Peak pooled pages | 7 |
| Rejected commands | 66 |
| State or RAM divergence after correction | 0 |

The 896-byte peak earlier-page payload (seven 128-byte pages)
excludes metadata and registers, and is workload-specific.

## Fault containment

An injected read failure and a partial interrupt-stack write failure
hold the published state and pending events. Reset restores CPU,
scheduler and all application words. A corrupted reserved checkpoint
bit is refused. Finally, a fault injection replaces the pointer read
by the indirect store with address 2200, outside the write admission
set. The attempted write faults before the unauthorized RAM word
changes, and the controller quarantines publication. Partial internal
mutations of other words are not claimed to be committed or recoverable
without reset.

## Structural mapping

| Cyclone V resource | Count |
|---|---:|
| ALUTs | 4,601 |
| FFs | 1,835 |
| M10K | 17 |
| MLAB | 203 |

See [synthesis.json](synthesis.json). This is structural mapping only;
no physical placement, clock-closure or board qualification is claimed.
The two simulated peers use direct correction commands, not UDP.
