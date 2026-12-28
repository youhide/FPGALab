# 115 · Object attribute memory and confirmed sprite rendering

The original SNES CPU now uploads and reads the 544-byte OAM through the
normal blank-time PPU ports and bounded DMA. The new physical OAM aperture
shares the same memory owner and before-image journal as WRAM, VRAM and
CGRAM, with its paired-byte latch retained atomically with the CPU.

A separate serialized read-only RTL compositor reads the confirmed memory
image and renders a Mode 0 OBJ-only crop. This is an original LoROM
fixture, not an imported game or an actual cycle-accurate PPU raster.

![Actual RTL sprite crop, enlarged four times without interpolation](capture.png)

Run `bash test.sh` for OAM protocol, integrated original-ROM execution,
rollback and exact pixel comparison. Run
`bash reference-test.sh /path/to/snes9x_libretro.so` to additionally verify
the same original ROM and observed output against independent Snes9x.

[Read the study, methodology and limits](RESULTS.md).
