# 103 — Canonical mixed-memory rollback owner

The original 65C816, SNES WRAM aperture and PPU memory
ports now use one serialized, physical word-memory owner
instead of test-managed RAM arrays. Every guest write
merges its byte lanes with the old word, then commits
through the existing bounded Study 021 page journal.
The CPU receives completion only after the journal
and physical write succeed.

![Canonical memory ownership and measured replay](evidence.svg)

| Physical region | Canonical 32-bit word range | Bytes |
|---|---|---:|
| WRAM | $0000–$7FFF | 131,072 |
| VRAM | $8000–$BFFF | 65,536 |
| CGRAM (16-bit container, 15-bit color) | $C000–$C07F | 512 |

The live region is exactly 49,280 words, not a padded
power-of-two array. The default 32-page history pool adds
4 KiB, shared across memory kinds. A smaller four-page
configuration exercises real exhaustion. A new-page
write that cannot be logged never receives a successful
guest acknowledgment and causes a sticky quarantine.
This is a fail-closed fault model, not automatic recovery
from an interrupted CPU instruction.

The host test coordinator explicitly begins, ends and
rewinds memory frames, and requests a synchronized CPU
and device restore at an idle instruction boundary.
The owner restores the actual RAM contents in RTL.
A read-only host diagnostic can inspect canonical
physical words; this is not a public network or
confirmed video publication interface. The implementation
is single request at a time, without renderer/DMA
concurrent arbitration.

```sh
bash test.sh
```

The direct test checks complete physical images before
and after rewind, partial writes, bounded history and
quarantine. The integrated test runs an original
CPU program with WRAM alias reads/writes, VRAM tile
writes and CGRAM palette writes, rewinds the physical
memory through the journal, restores only CPU/device
registers, and runs again.

[Measured results and limitations](RESULTS.md).
