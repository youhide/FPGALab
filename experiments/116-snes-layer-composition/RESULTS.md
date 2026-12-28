# 116 · Results: a unified 2bpp/4bpp and sprite compositing subset

| Mode 0 (BG1 2bpp) | Mode 1 (BG1 4bpp) |
|---|---|
| ![Actual Mode 0 RTL crop](mode0.png) | ![Actual Mode 1 RTL crop](mode1.png) |

| Measured item | Mode 0 | Mode 1 |
|---|---:|---:|
| Actual CPU boot slices | 18 | 18 |
| Integrated physical word checks | 98,883 | 98,883 |
| Modeled virtual master ticks | 41,604 | 41,732 |
| OAM readback independently matched | 10 bytes | 10 bytes |
| Actual crop compared to independent emulator and oracle | 16,384 exact | 16,384 exact |
| Tested BG/OBJ priority cases | 12 | 12 |

The two original ROMs yield 32,768 exact crop pixels in total.
The Mode 1 fixture uses palette color indices above 3 to independently
exercise the upper two bitplanes. All twelve priority cases are
nonempty in both scenes; the software oracle logs the actual number
of winning pixels for each. For reference, the same object-priority
case counts are:

| OBJ priority | BG high | BG low | BG transparent |
|---:|---|---|---|
| 0 | BG (17) | BG (13) | OBJ (20) |
| 1 | BG (2) | BG (21) | OBJ (2) |
| 2 | BG (12) | OBJ (10) | OBJ (19) |
| 3 | OBJ (69) | OBJ (96) | OBJ (85) |

A single retained device architecture now supports the restricted
BGMODE values 0 and 1 with BG1 and OBJ enabled on the main screen.
The original LoROM variants each boot through the instruction core,
upload OAM, the selected 2bpp/4bpp planar tile, the 17-row tilemap and
palette through native register writes and bounded DMA, and set BG1
scroll X=3, Y=2. The independent full reference raster includes the
first hidden scanline offset, which is accounted for in the 128×128
crop extraction.

The RTL renderer reads a confirmed immutable copy of the physical
WRAM/VRAM/CGRAM/OAM journal image. It decodes both BG depths, flips
and transparent background pixels, selects the first nontransparent
object in OAM order, and applies the restricted priority ladder
OBJ3 > BG1.high > OBJ2 > BG1.low > OBJ1 > OBJ0. The original fixture
contains overlapping small objects, a clipped negative-X object and
a flipped large object. For each of four object priority levels,
the original scene exercises high, low and transparent BG1 regions.
The observed winner in all twelve combinations matches independent
Snes9x and the independently decoded software pixel oracle.

The mode bit is retained with the CPU and memory/device state
(972-bit device checkpoint). The final slice is rewound and replayed
before the confirmed image is captured.

## Scope

Mode 1 BG2 and BG3, 16×16 background tiles, other PPU modes, subscreen,
color math, windows, scroll timing effects, sprite overflow, full
raster scheduling, HDMA and APU behavior are **not** implemented by
this crop renderer. Other BGMODE writes remain refused. This is an
object/background compositing gate across two depth modes, not complete
Mode 1 hardware or arbitrary SNES ROM compatibility. The separate
immutable renderer is not a live scanline arbiter. No vendor fitter,
physical timing, bitstream or board programming is implied.

References: [Anomie SNES Register Explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt),
BGMODE, BG tilemaps, scroll and sprites; independent
[Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37).
No third-party ROM or emulator binary is distributed.
