# 115 · Results: original OBJ compositor and memory access

![Confirmed RTL sprite crop, enlarged 4×](capture.png)

| Verification | Result |
|---|---:|
| Original ROM boot | 7 instruction slices |
| OAM physical content | all 544 bytes exact |
| OAM port readback vs Snes9x | 10 bytes exact |
| Integrated physical word checks | 98,883 |
| Modeled virtual ticks | 18,024 |
| RTL crop vs independent Python and Snes9x | 16,384/16,384 exact |
| Non-backdrop pixels | 366 |

Actual readback: `14 14 00 30 10 02 00 00 14 14`.

The new OAM decoder implements the saved 9-bit word address in $2102/03,
the internal byte pointer, low-table two-byte write latch, immediate
high-table writes, high-table mirroring and pointer wrap. The direct
test checks a 17-fabric-cycle stalled word completion, checkpoint restore
between its two bytes, immediate high writes, aliases and refusals of
unsupported/active-display accesses.

The original 32 KiB LoROM runs actual machine code through the retained
65C816, PPU ports and bounded DMA. All 544 OAM bytes are initialized,
readback checks use $2138, and the complete physical journal is replayed.
The object-only scene is produced by uploaded original planar sprite
tiles, palette data and object records, not by hardcoded screen pixels.
OAM occupies 136 32-bit words from the canonical address `c080`, with
24 padding words completing a 32-word allocation page boundary. Device
checkpoint width is 971 bits.

The standalone RTL compositor scans 128 objects in priority order for
each pixel, using the actual confirmed OAM, VRAM and CGRAM image copied
through the core inspection port. The fixture includes overlapping
transparent sprites, two palettes, signed negative X clipping, horizontal
and vertical flips and a vertically flipped large object made from
four distinct tiles. The Python pixel oracle independently derives the
expected values from the original ROM's planar bytes and scene geometry.

![Actual independent full Snes9x screen](reference-full.png)

Snes9x 1.63 (official [source revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37))
runs the same original ROM. Both actual 128×128 RGB555 crops are compared
after normalizing Snes9x RGB565 samples. Both readbacks are independently
captured from CPU-written WRAM, and the bytes are directly compared.

## Model boundary

The measured subset is OBSEL=0 (8×8 and 16×16), no priority rotation, full
brightness, only OBJ plus backdrop, no BG priority mixing, and no use of
the second tile bank in the fixture. The rendering reader has a fixed
read-only snapshot interface, not a live raster-port arbiter. The full
PPU's 32-object/34-tile scanline budgets, status flags, active-display
OAM corruption, dot-level OAM evaluation, all OBSEL modes, color math,
windowing, HDMA and other modes are not modeled here. Force-blank and
VBlank accesses are admitted; rotation and unsupported OBSEL writes
fail closed. The VBlank reload is a nominal event model, not physical
timing qualification. The image comparison covers the crop, not the
entire 256×224 display or arbitrary commercial ROM compatibility.

References:
- [Anomie's SNES register explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt), OAMADDL/H, OAMDATA, OBSEL and sprite sections.
- [SNESdev PPU registers](https://snes.nesdev.org/wiki/PPU_registers).

No external game assets, emulator binary, vendor fitter outcome,
bitstream, board programming or hardware qualification are included.
