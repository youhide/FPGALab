# 112 — PPU readback and reverse DMA

The original CPU can now read selected VRAM/CGRAM ports,
and general DMA can transfer data in the reverse
direction from those ports into WRAM. The read-side
state is retained in the timed system checkpoint.
The same canonical physical word owner services reads
and writes of all three memory regions; reverse DMA
writes use its actual page journal.

![Measured readback and reverse DMA compatibility](evidence.svg)

The bounded blank-period PPU register model implements:

- VMADDL/H prefetch into a 16-bit VRAM read buffer,
  with explicit backpressure before the address write
  can complete.
- VMDATAL/HREAD return the buffered byte; the configured
  incrementing lane reloads at the current address before
  advancing the address. Both increment directions
  and remapping are supported.
- CGRAM low/high reads share the write selector and
  address, including index wrap and a retained PPU2
  open-data bit for the high-byte read.
- A physical backend read is never treated as a write.
  Only accepted writes use the journal's first-write
  page accounting.

The safe subset refuses unsupported or active-display
memory accesses. Reverse DMA is admitted only from
the implemented $2139/$213A/$213B ports into supported
WRAM apertures. The existing bounded transfer reservation
and exclusive bus ownership remain in place. Unsupported
direction/address-window combinations, large transfers,
HDMA and measured electrical/timing behavior remain
out of scope.

The unified 739-bit device checkpoint includes the
VRAM read buffer, validity, palette selector/latches
and existing timed DMA/CPU/BG1 state. Restore is still
restricted to a quiescent instruction boundary.

```sh
bash test.sh
# Optional independent original-ROM verification:
bash reference-test.sh /absolute/path/snes9x_libretro.so
```

The direct tests cover read stalls, mid-stream restore,
active-display rejection, DMA patterns, reverse address
wrap and capacity/unsupported refusals. The original
32 KiB readback program writes known memory values,
reads back both VRAM lanes and palette bytes, performs
reverse DMA, then waits in WAI. The lab rewinds the
real memory journal and repeats it.

[Measured results and independent reference](RESULTS.md).
