# 092 · 65C816 stack and control transfers — results

![Extended stack and pointer control evidence](evidence.svg)

## New paths

| Group | Encodings |
|---|---|
| PHD, PLD, PHK, PHB, PLB | 0B, 2B, 4B, 8B, AB |
| PEA, PER, PEI, BRL | F4, 62, D4, 82 |
| JMP (abs), JMP (abs,X), JML [abs], JSR (abs,X) | 6C, 7C, DC, FC |

The 13 new paths yield 251 implemented opcode encodings. PEA pushes
the literal word, PER pushes the next-PC-relative word, and PEI reads
a bank-zero pointer before pushing it. BRL and PER wrap the 16-bit
program counter without modifying PBR. Short indirect jumps load PC;
JML also loads PBR. Indexed indirect control in this experiment
accepts only PBR zero, deliberately fencing the other cases.

Special extended emulation pushes/pulls use full 16-bit intermediate
stack addresses. At retirement, S is normalized back to page one.
This policy applies only to those in-flight instructions; a hardware
interrupt immediately after one still uses ordinary emulation stack
wrapping. The architectural checkpoint remains 128 bits.

## Differential and actual-memory evidence

The independently implemented Rust model adds 13,312 targeted cases
(13 paths × eight E/M/X combinations × 128 cases) to the preceding
360,416 vectors. The cases include program-counter wrap, native and
emulation stack boundaries, page and bank pointer edges, nonzero PBR
restrictions, and bank loads.

| Check | Observed |
|---|---:|
| Distinct vectors | 373,728 |
| Executions (two bus-wait schedules) | 747,456 |
| Accepted reads | 2,169,762 |
| Accepted writes | 248,904 |
| Stalled cycles with restore refused | 4,838,079 |
| Total checked bus cycles | 7,256,745 |
| IRQ / NMI / masked IRQ boundary checks | 4,000 / 16,000 / 4,000 |
| Byte trace or architectural state mismatch | 0 |

The original actual-memory program runs the 13 new paths, including
word pushes, DBR/PBR transfer, native indirect jump/call/return,
long bank transfer and emulation PHD/PLD crossing a page. A pending
NMI immediately after an extended push proves the previous opcode
cannot leak its stack policy into hardware entry. Two replays
observe 42 actual stack writes. The previous actual-memory fixtures
for interrupts, addressing, ALU and RMW pass unchanged.

The 090 integrated memory ALU console passes without modifying the
game-like program: 128 input corrections, 131,072 RAM comparisons,
and fault containment. Both independent UDP loopback seeds pass with
the substituted CPU, including 131,072 additional RAM comparisons.
This is a compatibility regression, not a new game-compatibility claim.

## Structural mapping

| Cyclone V event-aware CPU | 089 | 092 |
|---|---:|---:|
| ALUTs | 2,759 | 3,060 |
| FFs | 333 | 333 |

See [synthesis.json](synthesis.json). No physical placement/timing
qualification is claimed. Remaining unimplemented encodings:
WDM (42), MVP (44), MVN (54), WAI (CB), STP (DB). Decimal arithmetic,
unqualified word-bank crossings, emulation long calls/returns and
indexed-indirect transfers in nonzero program banks remain restricted.
