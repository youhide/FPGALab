# 100 — SNES CPU memory aperture

The instruction-stepped 65C816 from Study 098 no longer depends
exclusively on its synthetic diagnostic memory map. This original,
conservative CPU-visible aperture gives it the 128 KiB work-RAM
region, its low-bank mirrors, upper-half LoROM offsets, and
the WRAM data and address ports. The CPU executes an original
reset-vector program; no commercial game or firmware is used.

![CPU aperture architecture and measured address scan](evidence.svg)

The physical memory backend remains separate: an accepted byte
transaction can be delayed by either RAM or ROM. WRAM mirrors
converge on one 17-bit physical address before journaling.
The 17-bit WRAM port pointer and last accepted byte form a
25-bit explicit peripheral checkpoint. It can be restored only
while the CPU request interface is idle. The system owner must
coordinate CPU, RAM and peripheral restoration; the test does
this with a complete external memory image, not a production
rollback journal.

## Defined aperture

- Full WRAM at $7E0000–$7FFFFF; first 8 KiB mirrored at offsets
  $0000–$1FFF in banks $00–$3F and $80–$BF.
- $2180–$2183 in those system banks: data port and write-only
  address bytes; the data pointer advances modulo 128 KiB
  on each accepted byte access.
- Upper half of each non-WRAM bank: 4 MiB logical LoROM
  offset, removing bank bit 7 and offset bit 15. This is an
  address aperture, not a cartridge capacity/mirroring policy.
- All other areas, ROM writes and reads of the write-only pointer
  registers are explicitly refused. This is intentionally more
  conservative than silicon; no claim of open-bus accuracy.

The map is a bounded interpretation of the Nintendo CPU memory
and WRAM chapters, with independently documented hardware
observations for the WRAM port and layout. See
[results and references](RESULTS.md).

## Reproduce

```sh
bash test.sh
```

Requires Icarus Verilog 12 or compatible. The default regression
scans every 24-bit address (about a minute depending on the host),
exercises valid/refused transactions and held requests, boots the
original program, restores its CPU/port and full RAM image,
and repeats the program. No hardware or ROM download is required.

This study does not implement complete LoROM/HiROM cartridge
decoding, SRAM, PPU, APU, DMA, HDMA, bus-cycle timing, open-bus
semantics or real interrupt scheduling. It does not modify the
Study 099 MiSTer candidate.
