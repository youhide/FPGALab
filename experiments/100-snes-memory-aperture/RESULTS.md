# Study 100 results

![Measured full CPU-address scan and coordinated replay](evidence.svg)

Test environment: Linux, Icarus Verilog 12.0. The independently
expressed numeric range oracle checks every address, including
all bank and device boundaries.

| Check | Observed |
|---|---:|
| CPU addresses classified exactly | 16,777,216 |
| WRAM aperture bytes including mirrors | 1,179,648 |
| Upper-half ROM aperture bytes | 8,323,072 |
| WRAM port address aliases | 512 |
| Explicit unsupported bytes | 7,273,984 |
| Original program retirements | 18 × 2 |
| Complete RAM bytes compared after restore/replay | 131,072 |
| Accepted direct and CPU byte requests | 140 |
| Accepted physical WRAM writes | 15 |

The two runs matched the entire 128-bit CPU checkpoint
(`05b400008033000001ff0000000000bc`), the 25-bit pointer/MDR
checkpoint (`00001db`), and all 131,072 RAM bytes. The ROM
program begins at $008000 through the reset vector at
$00FFFC. It writes via $2180 at the last WRAM byte and
wraps into $7E0000, verifies the low-bank alias and stores
to and loads from bank $7F. It retires STP after storing
known verification bytes in WRAM.

Held data-port requests leave pointer/MDR unchanged until
acceptance. A restore attempted while a CPU request is held
is refused. ROM writes, a write-only pointer read, an
unimplemented PPU register and an unimplemented cartridge
region are refused, with no backend selects or state mutation.
The test snapshots RAM externally and coordinates the two
checkpoint owners at an idle instruction boundary. This is
proof of the state contract, not a synthesized coordinated
rollback controller or a hardware timing result.

## References and scope

- Nintendo, *SNES Development Manual*, Book 1, chapters 21–22,
  CPU Clock and Memory Mapping and Super NES Functional
  Operation. [Manual index](https://snes.nesdev.org/wiki/SNES_Development_Manual).
- Anomie, *SNES Memory Mapping Doc*, revision 1.1, 2003:
  [original hardware mapping observations and access-speed test notes](https://github.com/gilligan/snesdev/blob/master/docs/memmap.txt).
- Anomie, *SNES Register Explanation*:
  [WRAM address/data register notes](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- [SNESdev memory map](https://snes.nesdev.org/wiki/Memory_map)
  and [MMIO registers](https://snes.nesdev.org/wiki/MMIO_registers)
  cross-check the conventional aperture and pointer behavior.

Original code and original test program only. No source or
manual text is redistributed. Lower-half cartridge decoding,
unimplemented devices, write-only reads and physical reset
values deliberately do not claim silicon equivalence.

The next integration is a bounded real memory-map peripheral
and a single canonical RAM/journal owner. The existing
Study 099 board-facing diagnostic remains separately gated
on official framework fitting. This study has no bitstream
or physical qualification.
