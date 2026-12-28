# Study 103 results

![Canonical memory owner and full physical comparisons](evidence.svg)

Linux Icarus Verilog 12.0. Both entry-point tests passed.

| Check | Observed |
|---|---:|
| Canonical live words | 49,280 |
| Direct full-image comparisons | 98,560 |
| Integrated full-image comparisons | 147,840 |
| Total canonical physical word comparisons | 246,400 |
| Total bytes compared | 985,600 |
| Integrated original CPU steps | 130 |
| Integrated journaled physical writes | 44 |
| Allocated pages per integrated execution | 3 |
| Default shared history capacity | 32 × 128 bytes |
| Direct exhaustion configuration | 4 × 128 bytes |

A masked write first reads the canonical word, merges
the enabled byte lanes, and uses the original Study 021
pool to preserve the first pre-write page image. The
RAM response and journal-write completion precede the
guest acknowledgment. WRAM mirrors, packed VRAM byte
lanes and CGRAM halfwords resolve before the journal.

The direct test compares every live word after a
frame containing writes to all three regions and again
after rewind. Two independent lane writes in a single
word use the same page. It then fills a four-page pool
and attempts a fifth distinct page; the new write is
not acknowledged, its live word stays unchanged, and
the owner stays quarantined. Unsupported host commands
and out-of-range inspection are refused.

In the integration, real CPU instructions store to a
low WRAM alias, read the corresponding physical bank
$7E address, write the initial tile and palette through
the PPU memory registers, then stop. Exactly three
canonical pages hold the history (one per memory kind).
The test compares all 49,280 words after the first
execution, uses the actual RTL journal to rewind, verifies
all words against the known deterministic initial
pattern, restores CPU/device registers and replays the
program. CPU state, device state, published memory frame
and all 49,280 words are equal after replay. No external
array copy or backdoor write restores live RAM in the
integrated test.

The compact layout holds 197,120 live bytes plus 4,096
history bytes in the default configuration (201,216 bytes
of modeled memory capacity before tags/control). This is
a logical capacity count, not an FPGA RAM utilization
result. Physical resource mapping and timing are untested.

The coordinator uses instruction boundaries, not a full
SNES frame scheduler. Inspection must be treated as
diagnostic, including when the current frame is not
confirmed. The owner has no arbitration for concurrent
rendering or DMA; unsafe overflow/fault is sticky and
requires deliberate reinitialization, not a transparent
in-flight CPU retry. Production admission must reserve
enough history before starting work. No physical
programming or qualification is claimed.
