# 105 — Confirmed tilemap presentation

The actual original 65C816 now writes a 4×4 tilemap, two
planar tiles and four palette colors through the PPU ports,
using the shared physical RTL memory journal and bounded
instruction-slice coordinator. A separate display sampler
reads only a stable **confirmed** boundary and atomically
publishes a complete diagnostic image.

![Actual confirmed RTL image, nearest-neighbor enlargement](confirmed-image.png)

This is a measured 32×32 RGB555 image, magnified to
384×384 without interpolation. Every pixel comes from
the RTL simulator, not a recreated illustration.

The renderer requests canonical read-only VRAM tilemap
and bitplane words and CGRAM colors. It supports a single
4×4 diagnostic tilemap using 2bpp tiles, palette groups,
horizontal/vertical flips and backdrop selection.
Forced-blank black output is implemented. It deliberately
does not implement a complete SNES PPU, raster scan,
scroll, priorities, color math, brightness DAC, sprites,
or timing.

The source owner must grant exclusive inspection access
and hold the source at the current confirmed memory
boundary. The test integrates a source lease: new CPU
commands are gated while rendering, and the renderer
checks source readiness/epoch through each read and
before every pixel commit. An aborted render drains the
outstanding read and discards its staging bank.
Only a complete 1,024-pixel image swaps the front bank.

```sh
bash test.sh
# Optional actual capture:
CAPTURE_PNG=/tmp/confirmed-image.png bash test.sh
```

The default test verifies the real CPU-written image twice
and deliberately interrupts an intervening render. It does
not read ahead from speculative VRAM.

[Measured results](RESULTS.md).
