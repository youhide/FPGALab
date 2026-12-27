# 041 · Shared-clock scanout — results

![Actual captured scaled test pattern, rendered from RTL palette indices](confirmed.svg)

The scanout reads a 160×120 indexed frame at a 4× integer scale, maintaining
front/back ownership and changing the visible tag only at a complete scan
boundary. It uses an identical 50 MHz clock for the source and display logic,
with a divide-by-two enable for nominal 25 MHz pixels.

## Simulation

Both the baseline and registered-read variant produced identical captured
pixel data. Each run compared two complete confirmed 640×480 rasters, or
614,400 active scaled pixels, with an independent test-pattern function.
The test also checked all 800×525 scan coordinates, exact clock-enable
cadence, 112,800 blank positions, 50,400 horizontal-sync-low positions,
and 1,600 vertical-sync-low positions per complete scan. A 777-pixel
partially written and aborted image was never displayed. The image above
comes from the actual second confirmed simulated raster.

## Memory architecture and open route

![RAM inference and model timing comparison](evidence.svg)

The first design conditionally read memory into the display output
register. Yosys could not merge the gated read into a synchronous block
RAM port, and mapped the memory to 9,600 MISTRAL_MLAB cells. Its mapping
completed; the inefficient candidate's route was manually stopped during
placement, so it has no measured route frequency.

An unconditional registered RAM read in the first half of the two-clock
pixel period permits block RAM inference and lets the second half register
the pixel and aligned sync outputs. The prior scan timing and observed
pixel values remain identical.

| Yosys mapped resource | Gated read | Registered read |
|---|---:|---:|
| Total cells | 18,629 | 691 |
| MISTRAL_MLAB | 9,600 | 0 |
| MISTRAL_M10K | 0 | 40 |
| MISTRAL_FF | 265 | 269 |

The registered-read probe routed on the exact 5CSEBA6U23I7 device using
seed 3 and timing-driven rip-up. It passed all 50 MHz checks:

| Stage | Model frequency |
|---|---:|
| Placement | 90.73 MHz |
| Routed | 97.30 MHz |
| Final | 86.28 MHz |

Exit 0. Packed resource counts include 368 MISTRAL_COMB, 269 MISTRAL_FF,
40 MISTRAL_M10K and 14 MISTRAL_IO. See [measurements.json](measurements.json).
These are modeled results for the standalone scanout probe, not a physical
video-interface qualification.

The scanout rate at nominal 50 MHz is 25 MHz pixel-enable, approximately
59.52 complete scans/s. This is not a claim of exact physical VGA mode
compliance. Board-level pixel clock, transmitter configuration, I/O
electrical standard and physical timing remain unqualified. No physical
device was programmed.
