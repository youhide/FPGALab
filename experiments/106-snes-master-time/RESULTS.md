# Study 106 results

![NTSC raster timebase and external CPU cycle counts](evidence.svg)

Linux Icarus Verilog 12.0. Both tests passed.

| Check | Observed |
|---|---:|
| Measured address-table page edges, both MEMSEL states | 262,144 |
| Normal NTSC noninterlaced field ticks | 357,368 |
| Short-line NTSC noninterlaced field ticks | 357,364 |
| Total master-tick geometry comparisons | 714,732 |
| Total dot events | 178,160 |
| Original CPU boundary steps, two executions | 32 |
| Accepted external bytes per execution (after reset) | 52 |
| Per-run fast / slow / extra-slow bytes | 35 / 14 / 3 |
| External master time per execution | 358 ticks |
| Backend waiting fabric clocks, first / second | 15 / 203 |

The speed table is independently expressed as numeric
bank/range arithmetic against the experimentally documented
CPU memory map. It covers the speed classification of
both implemented and unimplemented address areas; this
does not make their devices functional.

The normal and short fields are checked at every master
tick, comparing dot/subdot, H/V, HBlank, VBlank, overscan
VBlank and event emission. The long-dot state can be
restored while stopped; the identical subdot value is
rejected on a short line where it is not valid.

The actual CPU boots through its reset vector, jumps long
into bank $80 and writes MEMSEL to toggle the high-bank
ROM speed, writes and reads WRAM mirrors and addresses
the extra-slow manual controller registers, then returns
MEMSEL to slow mode and stops. The CPU-observed data
bytes and device state are checked. An independent
arithmetic trace oracle charges 6, 8 or 12 ticks for each
accepted byte. Both runs consume exactly 358 virtual
ticks despite substantially different backend waiting.
The coordinated CPU, WRAM-port, I/O, global MDR, MEMSEL
and raster checkpoints are identical; the test restores
three RAM bytes externally, as its focus is timing
rather than the existing Study 103 journal.

## References and scope

- Anomie, *SNES Memory Mapping Doc*:
  [hardware-observed address-region speed table](https://github.com/gilligan/snesdev/blob/master/docs/memmap.txt).
- Anomie, *SNES Timing Doc*:
  [clock geometry, refresh, CPU and interrupt timing observations](https://github.com/gilligan/snesdev/blob/master/docs/timing.txt).
- Anomie, *SNES Register Explanation*:
  [MEMSEL register bit 0](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- [SNESdev timing](https://snes.nesdev.org/wiki/Timing).

The mapped master ticks are based on external byte
transactions, not full 5A22 instruction schedules. Backend
waits freeze modeled time. Nominal dot-boundary events
are not physical NMI/IRQ offsets, CPU refresh, internal
cycles or DMA scheduling. PAL, interlace, actual clock
generation, real-time throughput and hardware timing
remain unqualified. No bitstream or hardware was used.
