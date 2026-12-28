# 117 · Full three-background Mode 1 frame

The original SNES CPU now controls three ordinary Mode 1 background
register sets and the OBJ layer through the common device journal.
This study renders a complete 256×224 non-overscan frame from the
confirmed physical memory image instead of only an experimental crop.

![Actual full-frame RTL Mode 1 capture, BG3 high priority enabled](priority1.png)

The original LoROM configures BG1 as 16×16 tiles in a 64×32 map, BG2 as
8×8 tiles in a 32×64 map, and BG3 as 8×8 tiles in a 32×32 map with
independent scroll and layer priorities. The same original program
is generated with BG3 special priority disabled and enabled. An
OAM scanline cache reduces per-pixel object memory scanning.

Run `bash test.sh` to test both priority settings, or
`PRIORITY=1 bash test.sh` for one. The independent Snes9x comparison is
`bash reference-test.sh /path/to/snes9x_libretro.so`. The scripts generate
the original ROMs locally; they do not use any commercial game ROM or
download a third-party emulator.

[Study results, full evidence and qualification boundary](RESULTS.md).
