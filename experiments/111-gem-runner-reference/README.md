# 111 — Gem Runner independent SNES reference

The original Gem Runner program now explicitly configures
Mode 0, BG1 tilemap and tile-data bases, layer enable and
scroll writes through the CPU-visible SNES PPU registers.
The corresponding original RTL retains and restores the
BG1 configuration and shared scroll-write state. The
confirmed tile sampler uses that configuration rather than
fixed addresses.

![Actual RTL crop after gem collection](rtl-collected.png)

![Actual full 256×224 Snes9x 1.63 raster](snes9x-reference-full.png)

The same original 32 KiB LoROM-style ROM and directional
input sequence runs on the lab RTL and on an independently
built official Snes9x 1.63 emulator. Five actual 128×128
RGB555 crops (initial, Right, Right, Down, Left) and the
observed game-state bytes are compared. All five crop PNGs
are byte-for-byte identical.

## Reproduce

```sh
bash test.sh
python3 play.py --moves RRDL --output ./captures
```

The default tests need Icarus Verilog 12, Bash and Python 3.
They exercise BG1 writes, scroll latch and checkpoint
restoration, the original CPU/DMA/VBlank game, rollback and
pixel comparisons without external software.

The independent comparison is optional and uses a
locally supplied official Snes9x libretro shared library.
Build the pinned [upstream Snes9x 1.63 revision](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37)
according to its upstream instructions (Linux:
`make -C libretro platform=unix`). Then:

```sh
bash reference-test.sh /absolute/path/snes9x_libretro.so ./reference-captures
```

This generates our original ROM, executes it in both
implementations, obtains actual raster samples and
verifies state, pixel counts and PNG equality. No
Snes9x source, executable or external game ROM is
distributed in the laboratory.

## Scope

The RTL implements a constrained Mode-0 BG1 32×32
tilemap configuration with 8×8 tiles, tilemap and
tile-data bases, main layer enable and retained 16-bit
scroll latches. The renderer accepts tile-aligned
visible scroll, accounts for the first hidden scanline
(Y scroll −1 gives aligned row zero) and captures only
the 128×128 board crop. Unsupported mode/layer/map-size
and nonzero color-math/secondary-screen options are
refused. Non-tile-aligned visible scroll is not rendered.

Snes9x reference execution proves this original fixture
can run in an established independent implementation.
It does not prove general game compatibility, physical
SNES behavior, timing equality or complete 256×224
RTL rendering. [Measured results](RESULTS.md).
