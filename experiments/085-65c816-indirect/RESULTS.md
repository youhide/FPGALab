# 085 · 65C816 indirect and stack-relative addressing — results

![Pointer fetching and rollback evidence](evidence.svg)

## New paths and address contract

| Addressing form | LDA | STA |
|---|---|---|
| Direct indirect | B2 | 92 |
| Direct indexed indirect | A1 | 81 |
| Direct indirect indexed | B1 | 91 |
| Direct long indirect | A7 | 87 |
| Direct long indirect indexed | B7 | 97 |
| Stack relative | A3 | 83 |
| Stack relative indirect indexed | B3 | 93 |

The 14 new encodings bring the implemented opcode paths to 114.
For short direct pointers, aligned emulation addressing wraps
within D's page (for example, 12FF then 1200). Long pointer bytes
instead continue to the following page (12FF, 1300, 1301).
For a stack-relative pointer, the 16-bit pointer base is S plus
the operand in bank zero; the short pointer is combined with DBR
before adding Y. Load/store width is selected by M as before.

The engine tracks an in-flight pointer address and uses the existing
byte bus handshake for each component. This transient state never
enters the 128-bit architectural checkpoint. Restore attempts remain
fenced until retirement rather than resuming from a partially fetched
pointer.

## Differential and actual-memory evidence

The independent Rust reference retains the 219,104 prior vectors and
adds 14,336 targeted vectors (14 encodings × eight E/M/X combinations
× 128 cases, normalized in emulation). They cover pre- and post-indexed
pointers, aligned/unaligned direct pages, native and emulation stack
addresses, pointer boundary traps and full 24-bit address carry.

| Check | Observed |
|---|---:|
| Distinct vectors | 233,440 |
| Executions (two independent bus-wait schedules) | 466,880 |
| Accepted reads | 1,052,526 |
| Accepted writes | 158,884 |
| Stalled cycles with restore refused | 2,422,736 |
| Total checked bus cycles | 3,634,146 |
| IRQ / NMI / masked IRQ boundary checks | 4,000 / 16,000 / 4,000 |
| State or bus trace mismatches | 0 |

An original actual-memory program executes all 14 new encodings
in native mode under two independent wait schedules, plus an
emulation fixture checking short-pointer page wrap, long-pointer
page crossing, byte-width writes and stack-relative reads. It
compares final checkpoints and concrete memory bytes, with 30
actual writes in total. Two deliberately restricted pointer crossings
trap without writing. The previous 084 actual-memory fixture and
081 interrupt fixture also pass.

The 082 integrated rollback fixture passes with the expanded CPU
substituted without any changes to the console program:
32 divergent groups repaired, 128 corrections, 320 historical
frames and 131,072 RAM-word comparisons. Injected partial-write and
read faults remain unpublished. This regression does not yet use
the new addressing modes inside the deterministic console workload.

## Structural mapping

| Cyclone V event-aware CPU | 084 | 085 |
|---|---:|---:|
| ALUTs | 1,888 | 2,248 |
| FFs | 312 | 331 |

See [synthesis.json](synthesis.json). Structural mapping alone is not
physical placement, clock closure or electrical qualification. The
conservative boundary traps are limitations, not claims about actual
W65C816 fault behavior. No board was programmed.
