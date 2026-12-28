# 119 · APU bootstrap, original SPC700 instructions and shared ARAM

The console now contains a clean-room functional upload protocol for
the documented SNES CPU/APU ports and an actual original SPC700
instruction execution subset. The full 64 KiB ARAM uses a widened
17-bit physical address aperture in the same atomic page journal as
WRAM, VRAM, CGRAM and OAM. A fractional virtual APU clock and global
memory-owner hold make the CPU/APU interaction replayable.

![Measured original CPU/APU upload and shared journal](evidence.svg)

An original 65C816 LoROM uploads a 300-byte SPC700 program (crossing the
8-bit counter wrap) and a separate four-byte block, launches it, sends
two commands, and checks the actual DSP-independent SPC register, ARAM
and CPU-port results. The same original ROM runs independently on
Snes9x. No Nintendo IPL binary or copied implementation is included.

Run `bash test.sh` for the direct clock/reset/refusal checks, actual
SPC upload with mid-transfer and terminal rollback, and full-frame HDMA
integration regression. Run
`bash reference-test.sh /path/to/snes9x_libretro.so` for the independent
reference comparisons. [Read study results and scope](RESULTS.md).
