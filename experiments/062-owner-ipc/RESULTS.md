# 062 · Local MiSTer bus-owner IPC — results

![Local bus ownership and IPC verification](evidence.svg)

## Owner boundary

The physical SPI/UIO bus must be owned by the existing Main_MiSTer
process and serialized with ordinary framework operations. A Rust
guest sends fixed-length transactions rather than owning registers,
threads or hardware. The C++ session runs on the owner thread; at most
one complete request is processed each tick. Partial reads and writes
use nonblocking Unix stream operations, and partial input or stalled
reply expires after one second. No transaction remains selected across
poll ticks. The client sets bounded socket timeouts and invalidates an
unknown completion rather than automatically replaying it.

The fixed 28-byte network-order envelope contains a magic/version,
monotonic request ID, owner generation, word count, reserved fields
and up to four 16-bit words. The reply echoes the identifier and owner
generation with explicit OK, rejected, reset or broken status. HELLO
returns the current owner generation; subsequent requests are confined
to v2 identity, read and write frames. Invalid length/count, opcode,
reserved field, request sequence or generation is rejected before
selecting the bus. An owner generation change invalidates word replies
and even a success queued for IPC delivery. If a success envelope was
partially transmitted at reset, close rather than complete it.

This is a local owner component accepting an already-connected socket;
no filesystem listener, credentials, network service or physical bus
access is created. Deployment must restrict connection ownership and
integrate both enabled Main_MiSTer scheduling paths.

## Verification

| Fixture | Result |
|---|---|
| Rust guest / C++ owner over actual local Unix stream | Exact v2 read/write values |
| Reset on fourth selected frame | 4 acquisitions and 4 releases, 11 word calls; old guest poisoned |
| Partial input and blocked response | Owner remains nonblocking; closes on deadline |
| Malformed, split and stale request | Correct split assembly; invalid/stale never select bus |
| Reset after completed command but before IPC reply | Queued success replaced by reset |
| C++ owner / actual pinned hps_io RTL / Rust guest | Real sequence-zero STEP, frame register 1 |
| Actual RTL owner cleanup | 94 sessions released, 374 word calls, 19 reads, 4 writes |

The actual RTL C++ fixture drives the v2 prepared source with the 061
reduced PCM ratio through the normal selected-word interface. It uses
only test-specific subprocess commands and advances a bounded simulator
interval after deselection, reflecting the fact that a real FPGA
advances independently. It does not call a physical device.

The original callback adapter also compiled against the exact declarations
from pinned upstream [spi.h](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/spi.h)
and [fpga_io.h](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/fpga_io.h).
Both header hashes are checked by the optional test. No upstream
implementation is linked or executed, and no external repository or PR
is modified.

## Remaining platform responsibilities

The compile-only direct word callback is not deployable: [study 063](../063-bounded-owner-word/RESULTS.md) found unbounded upstream ACK waits and validates a bounded callback model.

The exact Main_MiSTer owner loop integration, real reset/reconfiguration
event notification, connection access control and shutdown lifecycle
must be reviewed before installation. The current component assumes
the owner reports every relevant reset with a never-reused generation
before returning a stale receipt. It does not independently detect a
physical reset. The full platform fitting, electrical configuration and
device acceptance remain unqualified. No board has been accessed.
