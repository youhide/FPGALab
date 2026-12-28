# Study 107 results

![Eight-channel DMA, exclusive CPU ownership and exact replay](evidence.svg)

Linux Icarus Verilog 12.0. Both entry-point tests passed.

| Check | Observed |
|---|---:|
| DMA B-address patterns | 8 |
| Direct accepted source reads / target writes | 69 / 69 |
| Direct modeled DMA master ticks | 704 |
| Direct preflight refusal cases | 6 |
| Actual CPU steps across two integrated executions | 86 |
| Integrated DMA source reads / writes | 48 / 48 |
| Integrated virtual DMA master ticks | 432 |
| Canonical physical word comparisons | 147,840 |
| Per-execution allocated history pages | 2 |

Direct tests check exact A/B addresses and byte data for
eight transfers of eight bytes covering every transfer
pattern. A multichannel transaction checks ascending
channel order, decrement with bank-local wrap and
fixed source mode. Backpressure is intentionally varied.
The rejected cases cover reverse direction, zero count
(large transfer), insufficient journal capacity,
unsupported B address pattern, source aperture crossing
and non-open frame; no descriptor is mutated by refusal.

An original CPU program configures forced blank and
VRAM/CGRAM ports, writes channel 0 for mode-1 transfer of
16 ROM bytes into VRAM, channel 1 for mode-0 transfer of
eight ROM bytes into CGRAM, and writes $420B with mask 3.
The CPU retires its trigger instruction before DMA takes
ownership; the test fails on any CPU/DMA active bus
overlap. Each successful run transfers 24 bytes in two
channels: 8 + 2 × 8 + 24 × 8 = 216 modeled master ticks.
Actual PPU write requests commit through the existing
canonical RTL journal, allocate just two pages, and
preserve unrelated word lanes.

All 49,280 physical words are compared after the initial
transfer, after actual journal rewind, and after the same
CPU program runs again from restored CPU, device and DMA
descriptor checkpoints. Full CPU, I/O, PPU, global MDR,
WRAM port and DMA descriptor state matches exactly.
No external RAM image is written during rewind.

## Reference and scope

- Anomie, *SNES Register Explanation*:
  [DMA register layout and transfer mode patterns](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- Anomie, *SNES Timing Doc*:
  [measured DMA byte, channel and alignment timings](https://github.com/gilligan/snesdev/blob/master/docs/timing.txt).
- [SNESdev CPU MMIO](https://snes.nesdev.org/wiki/MMIO_registers).

The controller is bounded and intentionally supports
only A-to-B memory/PPU accesses. The preflight assumes
exclusive bus ownership and conservative one new history
page per transferred byte. It guards modeled addresses
and descriptors, not all data-dependent peripheral
semantics. Backend rejection quarantines in-flight DMA;
there is no transparent mid-transfer rollback.

Virtual ticks are counted in the DMA engine, not yet
integrated into the Study 106 master timebase and real
frame scheduler. Precise entry/resume clock alignment,
HDMA, reverse movement, A/B electrical restrictions,
large transfers, concurrent renderer deadlines and
all remaining SNES timing and peripheral behaviors are
separate. No full hardware fitting, bitstream or physical
qualification is claimed.
