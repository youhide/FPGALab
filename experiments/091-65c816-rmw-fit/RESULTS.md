# 091 · 65C816 memory ALU and RMW offline fit — results

![Autonomous RMW readback and timing](evidence.svg)

## Autonomous diagnostic

The existing 087 independent target oracle exercises the updated 090
memory ALU and RMW path. The program adds LDY dp10 after INC dp10,
returning the live incremented memory counter in Y. The independent
oracle expects Y to equal AEE4 plus the current frame number,
irrespective of historical replay count. Corrected frames must not
increment the counter more than once in the final committed state.

| Check | Per reset run |
|---|---:|
| Commands | 74 |
| Publications / refusals | 66 / 8 |
| Forward frames / corrections | 34 / 32 |
| IRQ / NMI acceptances (including replay) | 31 / 32 |
| Clocks to pass after reset release | 97,532 |
| First / alternate target word | F83CBBD2 / 967435BF |
| Pointer / event counter | 5A05200C / BBCDCB00 |
| RMW counter word | 34ABAF06 |
| Expected final Y | AF06 |
| Incorrect oracle rejected | Yes |

Two reset runs match every checked result. The testbench also verifies
the actual stack words and full target/counter words, checks that
state does not escape during an outstanding command, and expects a
sticky verdict. The autonomous oracle validates the whole published
CPU checkpoint including Y; the simulation additionally observes
internal RAM for verification.

## Isolated place and route

| Check | Observed |
|---|---:|
| Device | 5CSEBA6U23I7 |
| Target | 50 MHz |
| Placement timing model | 86.75 MHz |
| Routed timing model | 52.09 MHz |
| Final signoff model | 53.93 MHz |
| COMB | 5,812 |
| FF | 1,910 |
| M10K | 17 |
| I/O | 4 |

All timing samples met the 50 MHz target. The smallest modeled
sample has 2.09 MHz of margin; the final modeled result has 3.93 MHz.
This is not a physical timing or electrical guarantee.
See [measurements.json](measurements.json).

No candidate binary is committed. The isolated probe does not
implement the full MiSTer platform framework; vendor build, HPS/PLL
and I/O qualification on the intended hardware are still pending.

A second independent toolchain invocation produced byte-identical
mapped JSON and candidate RBF (SHA-256
`665963d176265980c145a6c20b78d0fc0ff19720507d9ae9b9c36f662009190b`),
with matching [repeat.json](repeat.json) timing and utilization.
