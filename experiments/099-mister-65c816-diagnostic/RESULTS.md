# 099 · MiSTer 65C816 autonomous diagnostic — results

![Actual complete simulated PASS raster](captured-pass.png)

![Board-facing diagnostic architecture](evidence.svg)

## Latest CPU and explicit board-facing contract

The exact CPU and frame sources from Study 098 are included in a new,
source-only MiSTer evaluation project. The bounded console/rollback
controller and synchronous RAM are the same validated original
logic. The probe only adds explicit observed/expected checkpoints,
command/correction/refusal/publication counts and a count check at
final retirement. The diagnostic uses the usual standard HPS menu
reset; no v3 custom mailbox or host owner is enabled.

The pinned board framework connects `emu.CLK_50M` to
`FPGA_CLK2_50` (PIN_Y13, 3.3-V LVTTL). The original root-clock
constraint in `sys/sys_top.sdc` remains 50 MHz, and the board
device remains 5CSEBA6U23I7. The core uses one clock with a
pixel clock-enable and frame-latched telemetry. No new clocks,
pin assignments, timing exceptions or false paths are added.
The source prep only replaces the template example `Template.sv`
and `files.qip`, and selects multi-corner analysis/two workers in
the existing QSF. Complete timing/electrical validation still
requires the vendor fitter and TimeQuest.

The unused HPS extension selector and response bits are driven
low. This prevents an undefined unused extension mux selection
from corrupting ordinary HPS responses. The gamma capability
bit is explicitly absent. Actual HPS protocol tests read the
complete 46-byte configuration string and verify the three old
custom extension prefixes 0xF6A0–0xF6A2 do not become active.

| Source preparation | Result |
|---|---:|
| Unchanged pinned template source files | 75 |
| Exact original lab source files | 11 |
| Project metadata changes | 2 files |
| Hashed vendor input inventory | 89 |
| Named HPS ports verified against pinned declaration | 40 |
| Synthetic version/inventory/output guard tests (Study 080) | 6 pass |
| Existing output and modified template | Refused |

The actual prepared source list from `files.qip`, including the
copied `Template.sv` and pinned `hps_io.sv`, is elaborated in
the Linux test. No old Rally core or v3 mailbox sources are
selected in the QIP. The complete prepared framework is not
elaborated as a vendor netlist because its hard HPS and PLL
primitives require the official tool flow.

## Simulation evidence

Four configurations (stand-in and actual pinned HPS I/O; default
and optional framebuffer/dual-SDRAM interface ports) each run
a power/reset diagnostic and a menu-reset diagnostic. The
injected bad oracle fails, good LED verdict remains sticky until
reset, and unused external memory/SD/ADC/FB ports stay inactive.

| Individual diagnostic | Exact outcome |
|---|---:|
| Commands / correction publications | 74 / 32 |
| Expected refusals / publications | 8 / 66 |
| Confirmed final frame | 34 |
| Decimal setup checks | 114 |
| Expected and observed state | 400400008000200001FFAF06002235BF00000022 |

First reset-to-LED checks take 99,816 abstract board-clock edges.
Menu restart uses the actual framework status command, so the
measurement after the command returns excludes a few in-flight
reset cycles. All eight good diagnostic runs match the checkpoint
and final RAM words; all eight deliberately wrong oracles fail.

| Board-facing test | Checked |
|---|---:|
| Core/unused-port interface cycles across four configurations | 3,759,496 |
| Full PASS raster samples (default stand-in + actual HPS) | 840,000 |
| Exact RGB pixels compared by Python renderer | 614,400 |
| Active pixels per full frame | 307,200 |
| Positive HS / VS samples per full frame | 50,400 / 1,600 |
| Clock edges between first and final sample of full frame | 839,998 |
| Image mismatch or unexpected external bus activity | 0 |

The actual, stand-in and independently compiled prepared-project PASS images are byte-identical (PNG SHA-256 `cbbab6b8e5d566e45499203fd0edf1b337c87571055fa68f909d4cafeaed4c0c`). The
display captures use the RTL-generated pixels, not a static
mock-up. The snapshot changes only at frame boundaries in
ordinary operation; a diagnostic reset immediately invalidates
the old PASS telemetry while raster counters continue. The
frame remains 640×480 active within an 800×525 raster.

## Structural Cyclone V mapping

The entire original diagnostic and video logic (excluding HPS,
HDMI/scaler and framework hard IP) passes Yosys structural
mapping: 6,793 ALUTs, 2,356 FFs and 18 M10K blocks. This is
not a timing/fitter result for the complete MiSTer project.
Study 098's reproducible isolated diagnostic route remains a
separate result and does not qualify the larger wrapper.

## Next physical gate

The official-only build entry point prepares this latest
diagnostic, not the older v3 candidate. The prepared input
manifest and fresh output directory are required before the
vendor flow. Official Quartus 17.0.2 Build 602 availability
remains a dependency; no compile, programming, bitstream
distribution or hardware access occurred here.

Once a full official compile and manual timing/electrical
review succeed, the first approved physical test can be one
MiSTer running the standalone diagnostic and observing PASS,
menu reset and display stability. No second MiSTer, cartridge,
game ROM or remote peer is needed for this milestone. This does
not establish native netplay or SNES support. Real pin/cycle
behavior, ABORT, the disputed emulation indirect-X edge, complete
SNES memory/peripheral map including PPU/APU/DMA, cartridge
handling and host protocol for the new checkpoint remain
separate engineering milestones.
