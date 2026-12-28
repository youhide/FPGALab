# 114 · Automatic joypad read

The normal SNES automatic joypad interface is now part of the same atomic
CPU/memory/device rollback boundary as the previous arithmetic and DMA
experiments. A game can request automatic sampling through $4200, poll
$4212, and consume both ordinary controller words from $4218–$421B. The
unconnected secondary data lines return zero.

![Modeled automatic joypad timing](evidence.svg)

Run `bash test.sh` for the standalone and integrated original-ROM tests.
For an independent comparison using a separately built Snes9x 1.63 libretro
core, run `bash reference-test.sh /path/to/snes9x_libretro.so`.
No third-party ROM, firmware or emulator binary is included.

The modeled sample starts at dot 74 of the first non-overscan NTSC
VBlank scanline and completes after 4,224 virtual master ticks. Captured
button values and countdown are checkpointed; fabric stalls do not advance
virtual time. The model deliberately refuses early result reads, manual
serial-port access during sampling and NMITIMEN changes during sampling.
See [results and limits](RESULTS.md).
