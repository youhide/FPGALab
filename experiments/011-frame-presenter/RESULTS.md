# Study 011 · Coherent presentation across rollback

![Frame handoff architecture](architecture.svg)

## Actual simulated raster capture

<table><tr><td align="center"><b>Frame 34 — original inputs</b><br/><img src="before.png" width="320" alt="Original input timeline on frame 34"/></td><td align="center"><b>Frame 34 — corrected inputs</b><br/><img src="after.png" width="320" alt="Corrected input timeline on the same frame 34"/></td></tr></table>

*The testbench captured the actual RTL output pixels as PPM; the PNGs are identical apart from nearest-neighbor 4× scaling. The corrected timeline changes 64 of the 19,200 native pixels (the left paddle position). These are simulation captures, not HDMI photographs or illustrative mockups.*

## Method

- Linux x86-64 and Icarus Verilog 12.0. The producer clock has a simulated 10 ns period and the raster clock a 14 ns period; these periods intentionally differ and are not claimed physical clock rates.
- Simulate Rally to logical frame 34, then start rendering the original published snapshot. While it renders, correct two past inputs at frames 29 and 30 through the RTL rollback controller. The controller returns to logical frame 34 with a changed state, while the renderer continues using its latched original snapshot.
- Present the original complete image with tag 1. Start an image with tag 2, accept 800 of 19,200 pixels, and abort it. Render the corrected snapshot as tag 3.
- Scan a 160×120 active raster with a 192×132 total raster. Verify every active displayed pixel against an independent geometric reference using the state captured for its tag. Verify monotonically scanned coordinates, stable frame tag for a complete raster, black output before the first image, and absence of the aborted tag.
- Read out the original and corrected frame from the simulated display's pixel stream, convert to PPM and enlarge nearest-neighbor to 640×480 PNGs.
- Deliberately pause the pixel producer periodically to exercise asynchronous handoff and display repetition.

## Results — 2026-12-26

| Metric | Result |
|---|---:|
| Complete active rasters | 6 |
| Original tag-1 rasters | 3 |
| Corrected tag-3 rasters | 3 |
| Exact active pixel comparisons | 115,200 |
| Pixels accepted in aborted tag-2 render | 800 |
| Aborted-tag pixels displayed | 0 |
| Mixed-tag / incorrect-coordinate / wrong-pixel violations | 0 observed |
| Native pixel differences after correcting inputs | 64 |

## Interpretation

The two-clock RTL experiment demonstrates a double-buffered presentation policy that retains a complete frame while rendering or timeline correction proceeds, and switches to a complete newer frame only at a boundary. The actual before/after pixels reflect a corrected input at the same logical frame.

This does **not** verify clock-domain crossing timing on a physical FPGA, physical pixel clocks, HDMI, video/audio latency or real-time rollback speed. A device build requires CDC constraints, suitable dual-port memory implementation, and physical validation of the video path.
