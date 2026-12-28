# 120 · SPC timers, DSP configuration and raw BRR decoding

This study extends the retained SPC700 path with all three nominal
timers and a restricted real F2/F3 DSP parameter register interface.
An original CPU/SPC700 program checks timer polling and read-clear
behavior, uploads a third ARAM block containing original diagnostic BRR
data, then writes and reads actual voice-0 configuration.

![Measured raw BRR diagnostic samples from actual confirmed ARAM](evidence.svg)

The bounded RTL snapshot reader uses the retained DSP directory and
source index to decode the original sample's four BRR filters. Its
signed reconstruction is independently checked across 131,072
arithmetic cases, including all ranges, filters and signed-nibble
values, clamp and wrap. This raw codec output does not yet represent
the live S-DSP mixer or a complete audio voice.

Run `bash test.sh` for standalone timers, register and codec tests,
actual original SPC execution, full physical replay and raw sample
comparison. Run `bash reference-test.sh /path/to/snes9x_libretro.so`
for independent hardware-emulator response comparison. See
[results and scope](RESULTS.md).
