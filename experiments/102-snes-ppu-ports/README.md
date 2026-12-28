# 102 — PPU memory ports and planar tile pixels

The original CPU now writes actual 64 KiB VRAM and 256-entry,
15-bit CGRAM through a conservative subset of SNES memory
ports. A separate 2bpp tile sampler reads those memories
and produces original RGB555 pixels with horizontal and
vertical flipping.

![Actual RTL RGB555 samples, magnified nearest-neighbor](tile-samples.png)

These are four verified 8×8 tile orientations (normal,
horizontal, vertical and both flips), magnified without
interpolation. There is no commercial ROM or bitmap artwork.

The implemented write registers are $2100 (forced blank,
brightness state), $2115 (VRAM increment direction, size
and address remap), $2116–$2119 (word address and byte
lanes), and $2121–$2122 (palette address, low-byte latch
and 15-bit write). VRAM and CGRAM memory writes are accepted
only during forced blank or external VBlank. A blocked
backend holds the address, pointer and partial palette
write stable. Reads, active-display accesses and all
other PPU features are explicitly refused or unimplemented.

There are three independent physical memory backends
(WRAM, VRAM and CGRAM) and a coordinated CPU + device
checkpoint (128 + 145 bits). A system owner must still
restore every memory and the event timeline; the test
provides the complete external images. The sampler is
a constrained tile-data proof, not a full SNES PPU.

```sh
bash test.sh
# Optional measured-pixel capture outside the working tree:
CAPTURE_PNG=/tmp/tile-samples.png bash test.sh
```

Requires Icarus Verilog 12 and Python 3 for the optional
capture. The PNG comes from the simulator's samples,
not an independently redrawn image.

[Measured results and reference scope](RESULTS.md).
