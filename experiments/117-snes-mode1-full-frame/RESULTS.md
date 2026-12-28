# 117 · Results: full-raster Mode 1 main-screen subset

| BG3 special priority disabled | BG3 special priority enabled |
|---|---|
| ![Actual complete RTL frame 0, 2× nearest-neighbor](priority0.png) | ![Actual complete RTL frame 1, 2× nearest-neighbor](priority1.png) |

| Measured item | BG3 priority 0 | BG3 priority 1 |
|---|---:|---:|
| Original CPU boot slices | 57 | 57 |
| Physical memory checks | 98,883 | 98,883 |
| Virtual master ticks | 170,428 | 170,428 |
| Full raster exact vs independent oracle and Snes9x | 57,344 | 57,344 |
| Original OAM readback bytes exact | 10 | 10 |
| Final BG1 pixels | 33,764 | 19,976 |
| Final BG2 pixels | 18,968 | 11,513 |
| Final BG3 pixels | 3,402 | 24,745 |
| Final OBJ pixels | 268 | 168 |
| Final backdrop pixels | 942 | 942 |

Two actual full frames: **114,688 independently matched pixels**.
All five layer sources contribute visible pixels in each priority
setting; the special BG3 priority changes actual output, not merely
a retained control bit.

This is the first complete non-overscan 256×224 independent raster
comparison for this console architecture, using the same original
LoROM on the RTL instruction path and Snes9x. No protected game assets
or third-party emulator binary are included.

The original CPU program uses actual bounded DMA loops to populate
all three background maps, their original planar character data, the
palette and all 544 OAM bytes. BG1 uses a 64×32 map and 16×16 characters
with horizontal scroll 259; BG2 uses a 32×64 map and 8×8 characters
with vertical scroll 257; BG3 has a 32×32 map with 8×8 characters.
Each has independent scroll and tile/map base, opaque and transparent
regions, both priorities and flipped tile entries. The same original
program runs with and without BGMODE's special BG3 priority bit.

The expanded retained register bank is 160 bits. Its 1,131-bit
combined device checkpoint is restored alongside the CPU and physical
journal. The last boot slice is rewound and replayed, and the entire
49,440-word live memory image is checked before capture. The immutable
full-frame renderer reads that actual confirmed image, not expected
testbench pixel values.

The per-scanline object cache admits up to 32 candidate objects and
34 potential tiles before rendering that line, using conservative
whole-object tile accounting (including clipped portions). A separate
pressure test checks exactly 32/33 small objects and 17/18 large
objects, along with a rejection on the second scanline after 256
candidate pixels have streamed. The frame consumer **must stage** the
candidate and discard it on terminal rejection; the reader itself does
not claim atomic video publication or hardware overflow behavior.

The independent Python oracle decodes the original ROM's maps,
characters, palette and objects separately. A separately compiled
official [Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37)
executes the same original ROMs and returns the entire raster. RGB565
samples are normalized to RGB555 before byte-for-byte comparison.

## Remaining qualifications

Full **frame extent** is not full **physical timing**. The renderer
uses an immutable inspection image, not hardware scanline bus
arbitration, and the pressure accounting is an explicit conservative
guard instead of emulating STAT77 flags, exact object evaluation or
overflow truncation. The profile is Mode 1 main screen, full brightness,
non-overscan 256×224, OBSEL=0, no rotation, no subscreen, windows, color
math, mosaic, HDMA or mid-frame register writes. Other modes remain
outside this configuration. No APU, cart mapper enhancement chips,
complete commercial game compatibility, vendor fitter, physical board
or programming claim is implied.

Reference: [Anomie SNES Register Explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt)
for BGMODE, BG screen sizes, character sizes, scroll and Mode 1
layer priorities.
