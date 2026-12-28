# 118 · HDMA scanline scroll and rollback

The shared timed bus now includes a retained eight-channel HDMA table
walker with direct and indirect addressing, all eight transfer patterns,
and exclusive bus ownership. An original Mode 1 LoROM uses two active
channels to change BG1 horizontal and BG2 vertical scroll during a
visible field. Actual per-line register values drive the confirmed
full-frame renderer.

![Actual HDMA RTL full frame, enlarged 2×](capture.png)

Run `bash test.sh` for standalone eight-channel, bus-stall,
termination and original-ROM replay tests. For independent verification,
run `bash reference-test.sh /path/to/snes9x_libretro.so`; the same
original ROM is generated locally. No commercial ROM, external game
assets or emulator binary is included.

The compositor draws the complete 256×224 candidate from actual
confirmed memory and actual modeled scroll samples, not hardcoded
bands. Read the [study results and boundary](RESULTS.md).
