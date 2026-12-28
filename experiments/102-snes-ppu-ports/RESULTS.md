# Study 102 results

![All four measured tile orientations](tile-samples.png)

Linux, Icarus Verilog 12.0. Both entry-point tests passed.

| Check | Observed |
|---|---:|
| All 16-bit virtual VRAM addresses, 4 remap modes | 262,144 |
| Accepted directed PPU register writes | 44 |
| CGRAM blocked high-byte commit cycles | 8 |
| Integrated CPU steps, two executions | 122 |
| Integrated VRAM byte writes | 32 |
| Integrated CGRAM word writes | 8 |
| Verified tile RGB555 samples, all 4 orientations | 256 |
| Full VRAM words compared after restore/replay | 32,768 |
| Complete CGRAM words compared after restore/replay | 256 |

The independently expressed arithmetic oracle verifies all
address remap modes, two byte lanes and the 16-bit address
wrap. Directed writes exercise all increment-size codes,
increment on low versus high lane, CGRAM paired write,
15-bit truncation, palette-index wrap, VBlank and active
display refusal, and unimplemented VRAM read refusal.
A deliberately stalled palette high-byte request produces
no pointer/latch state change until actual acceptance.

The actual Study 098 CPU executes an original program
that configures forced blank, writes all 16 bytes of a
2bpp tile, writes the four original palette colors
(black, red, green, blue), then enables display. Execution
has staggered ROM, VRAM and CGRAM backend delays. Restoring
CPU, all device registers and the original externally owned
VRAM/CGRAM images, then repeating the same program, produces
identical CPU and device registers and all 32,768 VRAM
words and 256 CGRAM words. No WRAM write occurs in this
fixture. Each flip variant compares every pixel with
the independent arithmetic color-index oracle. The capture
has SHA-256:

`086d0c85777c57c7c5498dcbf017010c04224bc2441ec635bc406e7f61175a6f`

![Architecture and verification scope](evidence.svg)

## References

- Nintendo, *SNES Development Manual*, Book 1, PPU registers
  and CG-RAM: [manual index](https://snes.nesdev.org/wiki/SNES_Development_Manual).
- Anomie, *SNES Register Explanation*: [register behavior
  and VRAM address remapping](https://github.com/gilligan/snesdev/blob/master/docs/snes_registers.txt).
- [PPU registers](https://snes.nesdev.org/wiki/PPU_registers),
  [PPU memory access](https://snes.nesdev.org/wiki/Reading_and_writing_PPU_memory)
  and [CGRAM palettes](https://snes.nesdev.org/wiki/CGRAM).

All logic, program and pixel pattern are original. This
study preserves a conservative refusal contract rather
than silently pretending to emulate active-display
memory access or register read prefetch. Tile transparency
selects the backdrop entry; no layer or priority
composition occurs. Brightness is retained but analog
brightness and color math are not applied. No raster
timing, OAM, DMA, HDMA, complete PPU modes, APU, hardware
fitting or physical test is claimed. The official
Study 099 MiSTer framework build remains separate.
