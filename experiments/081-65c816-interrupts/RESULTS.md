# 081 · 65C816 interrupt boundaries — results

![Interrupt priority, stack and replay evidence](evidence.svg)

## Entry and return contract

In native mode, an interrupt saves PBR, return PC high and low,
and the status byte on the bank-zero stack. In emulation mode,
the stack wraps within page one and no PBR byte is saved.
Software interrupts consume the two-byte instruction, including
the signature, before saving the next PC; boundary IRQ and NMI
save the current next-instruction PC without fetching that opcode.
On entry, PBR is zero, D is cleared and I is set. RTI pulls status and
PC, and pulls PBR only in native mode. The emulation status marker
distinguishes hardware entry from the software entry; the live
width bits remain canonical.

The CPU requires the system to retain and restore the pending event
outside its existing 128-bit architectural checkpoint. A wrapper
without event inputs preserves the 079 integration interface.

## Differential tests

The independent Rust model and RTL start from the same canonical
state and compare every accepted byte transaction and final checkpoint.
The workload combines 28,000 mixed vectors, all 131,072 binary 8-bit
SBC operand/carry combinations from 078, and 16,000 balanced interrupt
boundary combinations. Each executes twice with different wait schedules.
The test changes interrupt inputs during busy stalls and attempts invalid
mid-instruction restoration.

| Check | Observed |
|---|---:|
| Distinct vectors | 175,072 |
| Executions | 350,144 |
| Accepted IRQ boundaries | 4,000 |
| Accepted NMI boundaries | 16,000 |
| Masked IRQ boundaries | 4,000 |
| Accepted byte reads | 724,496 |
| Accepted byte writes | 108,892 |
| Busy restores refused during stalls | 1,666,726 |
| Total checked bus cycles | 2,500,114 |
| State, byte trace or accepted-event mismatch | 0 |

A separate actual-memory program executes BRK in bank one, then a
nested NMI while the software handler is active. It verifies both
stack frames, NMI priority over simultaneous IRQ, masked IRQ in the
handler, return to the original program bank, COP, IRQ with no
opcode increment, and return to the next instruction. Two native
runs restore both CPU and stack RAM before replay; all observed
state and stack bytes agree. The emulation fixture checks wrapping
at `0100`, direct return without pulling PBR and the software/hardware
stacked status markers. 44 actual stack byte writes were observed.
A simultaneous restore, step and both pending events accepts only
the restore.

## Integration and mapping

The unchanged 079 two-peer journal fixture runs with the no-interrupt
compatibility wrapper: 32 divergent groups repaired, 128 late
corrections, 320 historical frames replayed, 131,072 exact RAM-word
comparisons and 7,488 total journal writes. The same fault quarantine
and reset behavior passes. This is a compatibility regression;
the new interrupt event inputs are not yet integrated into that
network rollback program.

| Cyclone V structural mapping, CPU only | 078 | 081 |
|---|---:|---:|
| ALUTs | 1,334 | 1,405 |
| FFs | 253 | 312 |

See [synthesis.json](synthesis.json). The new top exposes both event
inputs rather than optimizing them to constants. These are structural
mapping observations, not physical placement or timing closure.
No physical device was accessed, no board image was generated and
no commercial ROM was used.
