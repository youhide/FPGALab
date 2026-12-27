# 028 · Open raster probe — results

![Three rejected placements and one accepted registered variant](evidence.svg)

## Question

Can the experimental open Cyclone V flow retain the complete diagnostic raster
logic while meeting its 50 MHz clock-model target? Can a registered telemetry
boundary improve that result without changing scan timing or the outcome of
the autonomous test?

The same target device as 027 is used: 5CSEBA6U23I7. The observation mux selects
the RGB bytes, raster coordinates, active/sync/pixel-enable and diagnostic
verdict. The mux drives eight LED signals, not a display interface. The pins
are taken from the pinned MiSTer template; routing them does not qualify their
electrical configuration.

## Functional checks

- 1,024 raster observation samples across a complete scan, with 16,384 exact
  mux selections; active, blank, nonzero color and PASS are observed.
- 2,000 one-clock telemetry snapshots, compared to the direct diagnostic
  signals including observed/expected state, verdict and counters.
- Registered and direct raster positions, sync, active and pixel-enable match
  at every sampled mux selection; settled PASS output matches.
- The autonomous test retains 196 checks, 24 restorations and 12 rejections.

The registered variant explicitly permits one clock of diagnostic display
latency. The raster timing is not delayed. The test does not claim cycle-exact
pixel equality during transient diagnostic status changes.

## Model results

Yosys 0.52, nextpnr v0.11.1 and its pinned Mistral dependency are the identical
source-built flow from [027](../027-open-cyclonev/RESULTS.md). No timing override
or failure waiver is used.

| Architecture / seed | Early model (MHz) | Intermediate (MHz) | Final (MHz) | Exit | Decision |
|---|---:|---:|---:|---:|---|
| Direct / 1 | 79.76 | **49.57** | 50.05 | 1 | Reject |
| Direct / 2 | 70.79 | 50.96 | **49.55** | 1 | Reject |
| Direct / 3 | 74.40 | **48.04** | **46.30** | 1 | Reject |
| Registered / 1 | 78.67 | 53.28 | 53.76 | 0 | Pass (offline model only) |

A fresh invocation of the complete routing script reproduced the entire measurements JSON byte-for-byte, including all three rejected seeds and the accepted candidate hash. Candidate files from rejected runs are discarded. The registered variant's
final model frequency is 7.52% above the 50 MHz target. One passing placement
does not establish seed-independent timing closure.

| Packed backend resource | Direct | Registered |
|---|---:|---:|
| MISTRAL_COMB | 3,703 | 3,687 |
| MISTRAL_FF | 960 | 1,257 |
| MISTRAL_M10K | 2 | 2 |
| MISTRAL_IO | 14 | 14 |

The extra state costs 297 packed flip-flops in this mapping. These are backend
resource categories, not Quartus-fitted ALM counts. The exact measurements,
including the local accepted candidate hash, are in [measurements.json](measurements.json).

## Coverage boundary

This probe intentionally leaves HDMI, the full MiSTer system wrapper, clock
generation and ARM/HPS integration outside the experiment. In the pinned
[nextpnr backend](https://github.com/YosysHQ/nextpnr/blob/62e659ed6748e9f60b2a4aa25dd4fe79a9605881/mistral/bitstream.cc#L88-L111),
I/O standard and pull configuration remain TODOs and the driver uses a fixed
I/O setting. Its [primitive identifiers](https://github.com/YosysHQ/nextpnr/blob/62e659ed6748e9f60b2a4aa25dd4fe79a9605881/mistral/constids.inc#L99-L100)
include an HPS MPU general-purpose interface and oscillator, not complete
support for the MiSTer wrapper's PLL and memory bridge requirements. The
template's Quartus QIP/TCL and VHDL modules remain outside this open-flow
test. See the pinned [template preparation](../025-mister-adapter/README.md).

**No candidate has been physically tested or qualified for programming.**
Source-level functional correctness and the experimental modeled timing are
separate from physical-device signoff.
