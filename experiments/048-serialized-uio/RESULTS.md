# 048 · Serialized UIO session boundary — results

The official pinned [Main_MiSTer SPI header](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/spi.h#L16-L28)
declares EnableIO, DisableIO and a 16-bit spi_w operation. Its
[spi_uio_cmd_cont implementation](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/spi.cpp#L111-L142)
selects IO, transfers the command, and lets callers transfer additional
words before deselection. This provides a concrete boundary for a future
in-process, exclusive-owner platform adapter; it is not an invitation
to run a competing raw register driver alongside the existing system.

Our original WordBus abstraction only requires begin, word, and end. The
serialized adapter validates the extension frame before acquisition, loops
over its words, and releases an acquired session exactly once, including
on a transfer error. Failed release or ambiguous ownership poisons the
adapter. A future platform implementation must arrange exclusivity with the
ordinary system bus owner, not merely a separate application-local mutex.

![Scoped extension session ownership](evidence.svg)

Five Rust tests check normal ordering, uncertain transfer cleanup and
identical retry, failed end poisoning, ambiguous begin poisoning, and
invalid frame rejection before touching the bus.

The actual pinned hps_io simulation sends individual begin/word/end requests
from Rust with injected uncertain per-word receipts. The existing paced bus
and GP/mailbox sequence layers remain unchanged.

| Measured result | Count |
|---|---:|
| Corrected mailbox commands | 12 |
| Exclusive UIO sessions | 2,236 |
| RTL mailbox reads | 324 |
| RTL mailbox writes | 48 |
| Uncertain word receipts recovered | 82 |

The final architectural snapshot matches the same independent reference.
The HDL simulator rejects nested sessions, words outside sessions, or an
unreleased session at shutdown. All acquired sessions were released.

No actual Main_MiSTer modifications or external PRs were made. No physical
HPS registers or board interfaces were accessed. This tests the integration
boundary and does not implement the real platform's exclusivity or reset
coordination.
