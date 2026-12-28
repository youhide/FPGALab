# 116 · Mode 0 and Mode 1 BG1 + OBJ composition

This extends the journaled console to retain the Mode 0/Mode 1 BGMODE
bit and render a combined layer crop from the same confirmed memory
image. BG1 can use normal 2bpp Mode 0 or 4bpp Mode 1 character data,
while OBJ uses ordinary 4bpp sprite data and the OAM state from
[Study 115](../115-snes-objects).

![Actual Mode 1 RTL combined layers, enlarged four times](mode1.png)

Both original LoROM variants upload their character data, tilemap,
CGRAM and OAM through actual CPU/DMA operations, set non-tile-aligned
scroll, enable BG1 plus OBJ and leave a completed frame for inspection.
The compositor implements the Mode 0/1 BG1 and OBJ priority relation,
transparency, palette lookup and flip behavior within the restricted
crop. Every pixel is independently compared with the original ROM
software oracle and Snes9x.

Run `bash test.sh` for both modes, or `MODE=1 bash test.sh` for a
single mode. Run `bash reference-test.sh /path/to/snes9x_libretro.so`
for the independent emulator comparison. See [results](RESULTS.md)
for coverage and physical boundaries.
