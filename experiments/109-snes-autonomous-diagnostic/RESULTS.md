# Study 109 results

![Autonomous diagnostic and mapped resource counts](evidence.svg)

Linux Icarus Verilog 12.0, two resets of the same
autonomous diagnostic and a separately instantiated
bad-oracle variant per reset.

| Check | Per correct run |
|---|---:|
| Simulated fabric cycles from reset | 1,042,639 |
| Canonical physical words compared | 197,120 |
| Accumulated virtual master ticks including replay | 3,368 |
| Final published slice / retained floor | 2 / 2 |
| Bad-oracle comparisons before rejection | 4 |

The harness does not depend on testbench-owned memory
arrays. It runs the original CPU program to the first
slice boundary, advances through the DMA-driven PPU
writes and controller sampling, verifies every word of
the resulting physical memory, rewinds and checks
the baseline, replays a corrected controller input,
and repeats the original input. It checks exact CPU
and device checkpoint equality across replay and
confirms the current history. Final CPU state:

`053400008081000001ff000000000001`

Final modeled raster position:

`00000000013008`

Both good runs and the deliberately corrupted independent
oracle follow the expected verdict. The fixture source
regenerates exactly.

## Structural synthesis

Yosys 0.52 (git fee39a3284c90249e1d9684cf6944ffbbcbb8f90),
matching ABC, `synth_intel_alm -family cyclonev -nodsp`,
`check -assert`: exit 0.

| Mapped primitive | Count |
|---|---:|
| ALUT (including arithmetic cells) | 10,478 |
| FF | 4,299 |
| M10K | 210 |
| MISTRAL_MLAB (32 × 1 primitive) | 839 |
| Global clock buffer | 1 |

The mapper initially refused the DMA preflight
combinational loop variable because its default
assignment was missing on a conditional path. The
original Study 107 RTL now explicitly initializes
that variable; affected Study 107, 108 and 109 regressions
all passed again and structural mapping then succeeded.
No DMA behavior or test expectations changed.

These are structural cell counts, not fitted ALM or
MLAB block utilization. Each mapped MISTRAL_MLAB cell
is a 32×1 memory primitive; the hardware MLAB capacity
is 32×20, with physical packing unverified. The target
A6 has 557 dedicated M10K blocks according to the
[Altera Cyclone V product table](https://docs.altera.com/api/khub/documents/s60vJiu_kjIh2yag_Ea_yg/content#page=2);
210 mapped M10K cells is about 37.7% of that nominal
count. Actual board framework, I/O, placement, timing,
packing and vendor resource reporting remain mandatory.
See the [embedded memory architecture](https://docs.altera.com/r/docs/683694/current/cyclone-v-device-overview/types-of-embedded-memory).
Complete counts: [synthesis.json](synthesis.json).

No fitting, timing closure, physical test, device
programming, playable SNES compatibility, or full
master-clock CPU model is implied.
