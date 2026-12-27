# 083 · 65C816 interrupt rollback offline fit — results

![Autonomous interrupt rollback diagnostic evidence](evidence.svg)

## Autonomous verification

The probe runs eight four-frame groups. Each group issues four
predicted frames, attempts one refused fifth frame and applies four
input corrections. Local inputs cycle through 1, 2, 3, 0; corrected
remote inputs 2, 3, 0, 1 schedule NMI, both events, neither event and
IRQ respectively. The final frame consumes the pending IRQ and reads
the actual counter in RAM.

The independent oracle accounts for each input directly, the event
contribution to the next already executed frame and any event still
pending in the checkpoint. It never derives expectations from the
console output. Each group contributes 6 local input units, 24 remote
input units and 96 event units, including the IRQ consumed in a later
frame. The final sum is `c800 + 8 × (6 + 24 + 96) = cbf0`.

| Check | Per reset run |
|---|---:|
| Commands | 73 |
| Accepted publications | 65 |
| Full-window refusals | 8 |
| Forward frames | 33 |
| Corrections | 32 |
| IRQ / NMI acceptances (including replay) | 31 / 32 |
| Clock cycles from reset release to pass | 81,186 |
| Final counter word | `bbcdcbf0` |
| Final stack words | `cbe0e90e`, `00800100` |
| Incorrect oracle rejected | Yes |

Two independent reset runs produce identical results. Simulation also
checks that a speculative state cannot escape while a command is
outstanding, and that pass/fail remains sticky. The eight groups include
a correction to an unchanged input; the correction still exercises the
same transaction and replay contract.

## Offline structural and timing evidence

| Check | Observed |
|---|---:|
| Device | 5CSEBA6U23I7 |
| Requested frequency | 50 MHz |
| Placement model | 84.83 MHz |
| Routed model | 56.53 MHz |
| Final signoff model | 56.21 MHz |
| Combinational cells | 4,352 |
| FFs | 1,855 |
| M10K | 17 |
| I/O | 4 |

The strict offline gate requires zero process exit status, every
reported frequency check passing, the final report reaching 50 MHz,
a normal completion marker and a candidate file. The seed-1 run met
all checks. Its 6.21 MHz modeled margin is not a silicon measurement.
The isolated pin assignment is the same diagnostic assignment as 079.

See [measurements.json](measurements.json) for the machine-readable
report. No candidate binary is committed. Neither electrical
characterization nor the complete official MiSTer framework is covered
by this experiment. Physical programming remains unqualified.

A second independent synthesis/place-and-route invocation generated
byte-identical mapped JSON and candidate RBF (SHA-256
`4729d052d2b99a72635a098b428b39583d9b3494f7c47c4fe10c79615b034f92`).
Its timing and utilization record is identical:
[repeat.json](repeat.json). The 081 and 082 regression suites and
the offline qualification evidence audit also passed again.
