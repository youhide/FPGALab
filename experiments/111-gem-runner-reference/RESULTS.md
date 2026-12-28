# Study 111 results

![Actual reference-emulator full raster after collecting a gem](snes9x-reference-full.png)

Linux, Icarus Verilog 12.0, Python 3, and Snes9x 1.63
built from official source revision
`921f9f7b83660eb44ad263022a57a4a029057c37`.

| Check | Observed |
|---|---:|
| Direct BG1 scroll writes / independent latch comparisons | 1,024 |
| Explicit unsupported mode/layer/map operations refused | 5 |
| Direct actual game input sequence | RRDL |
| Identical observed game states | 5 |
| Actual RGB555 crop pixel comparisons per state | 16,384 |
| Total RTL ↔ Snes9x pixel comparisons | 81,920 |
| Identical crop PNG files | 5 |
| Snes9x actual reference raster | 256×224 RGB565 |
| RTL confirmed board crop | 128×128 RGB555 |

The same original LoROM fixture includes actual BG mode,
BG1SC, BG12NBA, TM, scroll and other supported zero
configuration writes. Direct RTL register testing checks
the shared scroll-latch formula in 1,024 alternating
horizontal and vertical writes, physical base wrapping,
layer enable, checkpoint restore and fail-closed mode,
layer and map restrictions.

For the independent test the official emulator runs the
original ROM, using only our generated assets and no
external cartridge dump. The reference frontend uses
the libretro input callbacks, observes actual CPU-system
WRAM, and captures the emulator's actual video buffer.
Its RGB565 samples are normalized to the lab's RGB555.
The RTL executes the same input sequence in the original
turn-by-turn field model. Both independently verify the
five original game states against the arithmetic tile
oracle. The comparison then checks the two actual
output crops directly.

| State | Player | Gem | Score | Crop pixel result |
|---|---|---|---:|---|
| Initial | (2,2) | (4,3) | 0 | 16,384 exact |
| Right | (3,2) | (4,3) | 0 | 16,384 exact |
| Right | (4,2) | (4,3) | 0 | 16,384 exact |
| Down | (4,3) | (12,12) | 1 | 16,384 exact |
| Left | (3,3) | (12,12) | 1 | 16,384 exact |

All five crop PNGs are byte-identical. Example:
`rtl-collected.png` SHA-256
`ac099650c0455806c8959228f5065f34ec4b262ffd0a27e477af8ee429ab59e8`.

![Actual identical crop from RTL and normalized reference](rtl-collected.png)

The updated RTL rollback test also passes: six
initialization slices, five executed fields including
speculative work, 1,738,542 total virtual master ticks,
1,712,962 WAI idle ticks, 6,960 render requests and
49,152 independently compared pixels. The direct RRDL
RTL play test executes four fields, 1,381,254 virtual
ticks and 11,600 renderer read requests.

![Measured cross-implementation compatibility gate](evidence.svg)

## References and limits

- Official [Snes9x 1.63 source revision](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37),
  locally built and used as independent reference only.
- Nintendo *SNES Development Manual*, Book 1,
  [manual index](https://snes.nesdev.org/wiki/SNES_Development_Manual).
- Anomie, [SNES register explanation](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- [SNES PPU register definitions](https://snes.nesdev.org/wiki/PPU_registers).

The independent reference has actual frame execution and
full raster; the RTL does not model identical CPU cycle
or pixel timing. This test compares the visible board
crop and game-state fields, not the reference's full
raster, all internal registers or audio. It does not
constitute a full compatibility corpus, physical SNES
test or FPGA timing/board qualification. No proprietary
game program, recording, asset or firmware was used.
