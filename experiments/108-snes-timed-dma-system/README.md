# 108 — Unified timed CPU/DMA rollback system

The original CPU, external bus pacer, nominal NTSC timebase,
CPU I/O, PPU writes, bounded DMA and canonical three-region
memory journal now operate through one timed system.
CPU bus time and DMA time share a single virtual master
tick stream, with exclusive device-bus ownership.
The slice coordinator captures and restores the complete
time and device state, not merely memory and CPU registers.

![Unified timed system and measured replay](evidence.svg)

The quiescent checkpoint is 128 CPU bits plus 655 device
bits: 145 memory/CPU-I/O/PPU/MDR bits, 456 DMA descriptor
bits, MEMSEL and the 53-bit raster position. The system
prevalidates canonical CPU/time/device fields before a
coordinated restore. An instruction cannot begin while DMA
owns or is waiting to own the bus. A slice cannot publish
or advance while DMA has not drained.

The timed slice coordinator uses a 64-page history pool
and reserves 36 fresh pages before each instruction:
four for the current CPU write bound and 32 for the maximum
admissible general DMA transfer. If the reserve is
unavailable at a later instruction boundary, the open
slice is aborted through the real memory journal and the
complete preceding CPU, device, time and input state is
restored. Backend failure or unsupported behavior still
fails closed; no in-flight instruction or transfer is
silently restarted.

```sh
bash test.sh
```

The integrated test runs an original program which
configures DMA and PPU memories, samples manual controller
input, performs an actual rewind/corrected-input execution
and exact replay despite different backend delay
schedules. A second run creates real page pressure to
verify the combined CPU and DMA reservation.

This is not yet a video-frame or cycle-accurate scheduler.
External CPU transaction timing and nominal DMA byte
timing advance the modeled NTSC timebase; missing CPU
internal/dummy cycles, measured refresh, DMA alignment,
interrupt offsets, WAI clock advance, HDMA and concurrent
renderer time remain separate. No physical hardware
timing or qualification is claimed.

[Measured results](RESULTS.md).
