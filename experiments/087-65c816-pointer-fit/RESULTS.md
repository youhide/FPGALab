# 087 · 65C816 mutable-pointer offline fit — results

![Autonomous pointer-target verification and timing](evidence.svg)

## Autonomous verification

Eight groups each issue four predicted frames, refuse a fifth, then
correct inputs 2, 3, 0, 1. The local values 1, 2, 3, 0 contribute
respectively to the selected target. The independently calculated
target increments per group are 12 and 18. A final pair of frames
exercises both targets through the real LDA/STA indirect path; the
second adds four to the alternate target and schedules an IRQ.

| Check | Per reset run |
|---|---:|
| Commands | 74 |
| Publications | 66 |
| Refused full-window attempts | 8 |
| Forward frames | 34 |
| Correction transactions | 32 |
| IRQ / NMI acceptances (including replay) | 31 / 32 |
| Clocks to pass after reset release | 90,082 |
| Event counter word | `bbcdcb00` |
| Stored pointer word | `5a05200c` |
| First / alternate target words | `f83cbbd2` / `967435bf` |
| Final stack words | `35bbe90e`, `00800100` |
| Incorrect oracle rejected | Yes |

Two reset runs reach the same result. The autonomous diagnostic
checks each published CPU checkpoint; the simulation additionally
checks both target words, the pointer, the separate event counter
and stack bytes. It rejects an intermediate speculative publication
and checks the verdict stays sticky. The diagnostic does not claim
that every RAM word is checked in hardware; 086 has full RAM comparisons.

## Offline place and route

| Check | Observed |
|---|---:|
| Device | 5CSEBA6U23I7 |
| Target | 50 MHz |
| Placement timing model | 92.69 MHz |
| Routed timing model | 60.01 MHz |
| Final signoff timing model | 57.93 MHz |
| COMB | 5,244 |
| FF | 1,908 |
| M10K | 17 |
| I/O | 4 |

All timing samples, final report and process exit satisfied the
strict gate. The 7.93 MHz model margin is not a physical measurement.
Machine-readable evidence: [measurements.json](measurements.json).

No physical board is accessed and no candidate binary is committed.
The open-backend HPS/PLL and I/O standard limitations remain;
this isolated route does not qualify the complete board wrapper.

The second independent synthesis and route produced byte-identical
mapped JSON and candidate RBF (SHA-256
`bb693cbf758c3bf456285234e2d5e77dc961412afeb3f0a069f10d4e0ad55583`).
See [repeat.json](repeat.json), which matches the first complete report.
