# Study 016 · Synthesis Baseline

The integrated CPU console now has a synthesizable top and synchronous word RAM, replacing its simulation-only memory model. Both clock configurations passed the same exact integrated reference checks. Yosys 0.52 mapped both designs to Cyclone V-family primitives with no reported structural errors.

![Portable synthesis top](architecture.svg)

## Technology-mapped resources

The two mapping runs differ only in whether the raster pipeline uses an independent clock or the source clock. Both use the complete console, 16 KiB live RAM, four 16 KiB history banks and a double-buffered 160×120, 8-bit indexed raster. The logical array payload is 117.5 KiB, including 37.5 KiB for video.

| Mapped primitive type | Dual clock | Shared clock |
|---|---:|---:|
| ALUT2–6 (sum) | 10,752 | 2,562 |
| Arithmetic ALUT | 1,295 | 1,328 |
| FF | 2,116 | 2,113 |
| M10K | 80 | 120 |
| MLAB | 10,214 | 614 |
| NOT | 27 | 27 |
| Total cells, including 10 scope markers | 24,494 | 6,774 |
| Structural check findings | 0 | 0 |

![Measured mapped resources](resources.svg)

The shared-clock configuration reduces the mapped ALUT2–6 count by approximately 76.2% and the MLAB primitive count by 94.0%. The M10K count increases by 40, because the video memories now map to synchronous block memories in this Yosys backend. The dual-clock raster instead maps to a large number of small MLAB primitives. The mapping primitive counts are **not** fitted physical ALMs, packed MLABs, or an occupancy percentage for a specific device. This is a tool/backend-dependent architectural observation rather than a statement that every dual-clock RAM implementation requires these resources.

Raw [dual-clock statistics](dual-stat.json) and [shared-clock statistics](shared-stat.json) are saved. Run `bash synth.sh /tmp/fpgalab-synthesis all` to reproduce the mapping and generate logs. Both runs completed `check -assert` without errors. I/O pads and global clock buffers were intentionally not inserted; board-level constraints are outside this experiment.

## Functional verification before synthesis

- 4,104 RAM transactions checked 4,096 live words, final address in the history memory, out-of-range rejection, response stability under stalls, mutations and reset recovery.
- Boot populates the live memory in 4,096 rising edges without initializing it through the testbench. Other banks are invalid until the undo controller records them.
- Both integrated clock configurations passed the original experiment 013 workload: 15 host commands, two host rejections, two confirmation rejections, two register checkpoints and 8,192 exact post-rollback RAM words.
- Each configuration matched 96,000 raster pixels and 1,664 tagged PCM samples, with no speculative output.

![Actual shared-clock confirmed raster](confirmed.png)

The image is the final confirmed diagnostic raster emitted during the independent simulation test of the shared-clock top, enlarged from 160×120 with nearest-neighbor scaling. It is not a physical hardware screenshot.

## Limitations and next step

Yosys technology mapping is not Quartus fitting, timing closure, board programming or a post-mapping functional equivalence proof. The source and display reset handoff, memory collision assumptions, output pacing, clock constraints and device-specific packing still require validation. The shared-clock mode currently runs its pixel pipeline from the same clock as the CPU, without a board-specific pixel clock or enable generator. The next step is a small transactional host interface that can be tested in Linux before integrating a board-specific ARM–FPGA transport.

No physical device, commercial console core, HDMI electrical interface or ROM was used.
