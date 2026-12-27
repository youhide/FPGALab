# 042 · HPS console with shared-clock scanout — results

![Actual confirmed scaled console raster](confirmed.svg)

The behavioral HPS wrapper now sends commands to the existing pooled CPU
console while its 160×120 committed frame is read out at 640×480. The memory
banks and source protocol are reused; the video clock domain becomes the
same 50 MHz domain, and nominal 25 MHz pixels are qualified with an enable.
The raster capture above comes from actual RTL output. Its 640×480 pixels
are checked for exact 4×4 replication before compact SVG conversion.

## Linux simulation

96 GP segments yielded 48 real mailbox bus operations. A step, confirmation
and render command produced eight exact architectural snapshot words and
307,200 exact confirmed output pixels. The monitor also checked 256 PCM
samples, 2,048 diagnostic mux selections and H/V sync polarity and active
geometry. No separate display clock is needed in this variant.

## Open-flow route

Using the same hard HPS GP block, exact Cyclone V part, 50 MHz target and
timing-driven rip-up seed 3 as 036, the integrated variant passed:

| Stage | Model frequency |
|---|---:|
| Placement | 64.88 MHz |
| Routed | 53.71 MHz |
| Final | **54.26 MHz** |

The router exited zero, with all timing checks passing. A fresh synthesis and route reproduced the mapped JSON, all timing values, and candidate RBF byte-for-byte. The modeled margin
is 8.5%. Packed resource counts: 5,313 MISTRAL_COMB, 3,069 MISTRAL_FF,
57 MISTRAL_M10K, 14 ordinary I/O and one HPS GP hard primitive. The same
57 M10K blocks as 036 were retained, not a second copied framebuffer.
[Measured route data](measurements.json).

No device was programmed. Nominal raster timing is not physical pixel
clock qualification; electrical I/O, HPS CDC, framework integration and
transmitter configuration are separate requirements.
