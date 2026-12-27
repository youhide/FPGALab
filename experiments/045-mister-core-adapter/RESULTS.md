# 045 · MiSTer core-facing console adapter — results

![Official framework-facing adapter and original console](evidence.svg)

The original integrated console is exposed through the external template's
public emu port header, its hps_io component and core-specific EXT_BUS.
The pinned template owns its standard HPS interface. Our adapter claims
only the 043 extension prefixes, drives the 035 GP mailbox, uses the 041
scaled scanout, and holds paced PCM through the 044 nominal 48 kHz enable.
Unused external memory/peripheral outputs remain inactive.

## Pinned source preparation

The original 025 manifest verifies all **78** external template files
before any output is created. The new separate project contains
**18 original lab sources**, an explicit QIP source list and a build
manifest with hashes and hardware_qualified=false. Existing output
directories, modified templates and output inside the lab/upstream
checkout are refused. No third-party framework source is added to the
public repository.

The pinned actual HPS declaration contains all **40 named ports** used by
the adapter. A source scan verified the public EXT_BUS connections and
found no matching hex literal/wildcard for F6A0, F6A1 or F6A2 in the pinned
hps_io implementation. The prefixes are experimental, not allocated
across all MiSTer cores or future revisions.

## Linux verification

The same console wrapper ran four complete simulations against the actual
pinned emu header: behavioral HPS and the real upstream hps_io RTL, in both
default and optional-port configurations. The actual RTL test initializes
standard framework configuration and status via ordinary I/O transactions,
not hierarchical forced state.

| Quantity | Per run | Four runs |
|---|---:|---:|
| GP segments | 3,740 | 14,960 |
| Mailbox operations | 1,870 | 7,480 |
| Exact register words | 8 | 32 |
| Confirmed output pixels | 307,200 | 1,228,800 |
| Exact PCM samples | 256 | 1,024 |
| Framework port comparisons | 128 | 512 |

The paced PCM output is checked after each clock: 1,611,784 checks per
behavioral run and 1,611,812 per actual hps_io run, totaling 6,447,192.
Ordinary HPS transactions return the framework response rather than the
core extension's reply. The optional interfaces remain inactive.

This verifies the actual hps_io logic, not the entire MiSTer system top,
OS, bootloader, HDMI transmitter or physical pins. The core-facing adapter
has been prepared for standard vendor compilation but **no full Quartus
fit or complete open-flow framework build has been achieved**. The open
backend coverage of the wrapper's PLL/HPS/DDR features and electrical
settings remains a blocker. No candidate was programmed or distributed.
