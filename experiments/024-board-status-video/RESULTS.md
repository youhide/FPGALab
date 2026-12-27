# Study 024 · Board Status Video

A synthesizable diagnostic raster now displays the autonomous self-test verdict and exact checkpoint values without a host, game ROM, or framebuffer. The following images were captured directly from the RTL simulation.

## Passing trace

![Actual passing RTL diagnostic frame](pass.png)

The displayed values correspond to the 196 completed commands, 24 exact restores and 12 expected rejections from study 023.

## Deliberately failed trace

![Actual failed RTL diagnostic frame](fail.png)

The simulation corrupted oracle vector 7. The screen correctly displays a red failure verdict, differing expected/observed state words, and reason 1 with vector index 07.

## Exact measurements

| Verification | Result |
|---|---:|
| Total raster positions checked | 420,000 |
| Active pixels per verdict | 307,200 |
| Blanking positions | 112,800 |
| Horizontal sync low positions | 50,400 |
| Vertical sync low positions | 1,600 |
| Distinct pixels between the two final verdict screens | 15,168 |
| Exact character pixels independently decoded | 32,480 |

The test captures a complete fresh frame after both self-test outcomes are stable. The character verifier parses the actual PPM output and checks the pixel glyphs for both verdicts, the three decimal counters and all expected/observed checkpoint hex digits. The optimized implementation produced byte-identical rasters to the initial renderer.

## Synthesis

Yosys 0.52 mapped the complete diagnostic (Rally, rollback sequencer, ROM, text and video logic) to Cyclone V-family primitives with no structural errors.

| Primitive | Count |
|---|---:|
| ALUT2–6 | 2,133 |
| Arithmetic ALUT | 1,227 |
| FF | 960 |
| M10K | 2 |
| MLAB | 132 |

The [raw technology-mapping statistics](synthesis-stat.json) are included. The renderer generates pixels procedurally and does not reserve a full screen framebuffer. Counts are mapped primitives rather than fitted physical occupancy.

## Board boundary

The design exposes a logical pixel clock enable, active-video signal, RGB and sync pulses. At a nominal 50 MHz input it produces a nominal 25 MHz pixel enable (approximately 59.52 Hz raster rate for 800×525 totals); no physical PLL, timing closure or display acceptance has been verified. Actual integration must use the platform framework's clock, reset, scaler and video conventions. The images above are real simulator output, not photos of a MiSTer.
