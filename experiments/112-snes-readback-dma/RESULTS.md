# Study 112 results

![Actual observed byte patterns and physical memory replay](evidence.svg)

Linux Icarus Verilog 12.0 and official Snes9x 1.63
independent reference, revision
`921f9f7b83660eb44ad263022a57a4a029057c37`.

| Check | Observed |
|---|---:|
| Directed PPU read operations | 15 |
| General DMA pattern tests with reverse wrap | 8 modes |
| Directed DMA accepted reads / writes | 71 / 71 |
| Directed virtual DMA ticks | 736 |
| DMA explicit refusal cases | 8 |
| Bounded instruction slices per original program | 3 |
| Reverse DMA bytes per execution | 12 |
| Complete canonical word comparisons | 147,840 |
| Total accumulated virtual master ticks | 7,832 |
| Actual RTL ↔ Snes9x readback bytes | 34, byte-identical |

The direct PPU test verifies buffer behavior with
different backend stalls, restoration partway through
a buffered read sequence, CGRAM address wrap and high
open-data bit, and rejected active-display access.
The DMA regression preserves all eight forward transfer
patterns, then checks reverse mode-1 read addresses and
WRAM bank-local address wrap. Extra rejected cases
include ROM destination and unsupported PPU read-port
pattern.

The original program exercises CPU-visible buffered
reads in both VRAM increment directions, a remap-1
increment-32 write followed by normal readback,
palette low/high reads with address wrap, and both
VRAM-to-WRAM and CGRAM-to-WRAM DMA. It executes in the
actual timed original CPU and memory system, rewinds
all physical regions using the RTL journal, and
replays from the retained CPU/device/time checkpoint.
Every physical word is checked after execution, rewind
and replay, including untouched bytes.

The exact same original ROM runs independently in
Snes9x; the reference frontend reads observed system
WRAM after the program's sentinel. The RTL test writes
its actual memory-owner responses to a capture file.
The two observations are byte-for-byte identical:

| WRAM address | Actual bytes (hex) |
|---|---|
| $0040 | `34 12 34 12 78 56 BC 9A 12 34 12 34 56 78` |
| $0050 | `D5 FF 12 34 57 13 68 24` |
| $0200 (VRAM reverse DMA) | `34 12 78 56 BC 9A F0 DE` |
| $0210 (CGRAM reverse DMA) | `D5 FF 12 34` |

Both systems execute only original fixture code and
data. Snes9x is a separately built reference; no
third-party emulator source, binary, game asset or ROM
is redistributed in the lab.

## References and limits

- Anomie, [SNES Register Explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt)
  describes the buffered-read and palette-selector behavior.
- [SNESdev PPU register reference](https://snes.nesdev.org/wiki/PPU_registers)
  and [PPU memory access](https://snes.nesdev.org/wiki/Reading_and_writing_PPU_memory).
- [Official Snes9x reference revision](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37).

The comparison covers the original exercised sequence,
not all interactions of buffered reads with writes,
all PPU1/PPU2 driven/open-bus bits, active display,
electrical contention, full DMA source/destination
semantics, physical CPU cycle timing, HDMA or all
commercial game behavior. The PPU read-buffer initial
validity is deterministic and requires explicit VMADD
setup; unmodeled access fails closed. No fitting,
bitstream or physical hardware is involved.
