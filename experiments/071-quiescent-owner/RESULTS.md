# 071 · Quiescent owner admission — results

![Quiescent port and reap-only supervisor validation](evidence.svg)

## Observed integration risk

The pinned Main_MiSTer `spi.cpp` selects FPGA, OSD and user I/O via
GPO bits 18, 19 and 20; bit 17 is the transaction strobe. The default
scheduler cooperatively switches poll/UI coroutines, and additional
yield calls exist in core and file-I/O paths. Merely being on the same
OS thread is therefore insufficient evidence that a port is idle.

The 071 owner checks all three select bits and the strobe before
activation/acquisition. While selected, the owner requires that the
user-I/O select is the only selected port. After invalidation or
ownership loss, subsequent data/control writes are suppressed.
The owner thread is published once with synchronized initialization.

While the port is occupied, supervisor polls still reap exited children
and enforce cancellation deadlines, but process no guest requests.
A continuously observed busy interval of one second faults the owner
and cancels its guest; a new lifecycle event is required to clear the
fault. That bound is an experimental policy, not a latency target for
real hardware.

| Native fixture | Observed result |
|---|---|
| 1,000 inactive polls | No platform I/O |
| 15 nonzero select/strobe combinations | All refused without any transfer |
| Foreign thread and lifecycle fence | Refused; no stale select/data writes |
| Stuck ACK | Bounded and released in same ready epoch |
| Busy deadline | 999 ms deferred, 1,000 ms expires once |
| Idle recovery / regressed clock | Passed / fail-closed |
| Reap-only polling with a real connected child | 100 polls; no selected request processed |
| Subsequent normal guest transactions | Two completed, both released |
| Invalidated child and non-cooperative child | Both reaped, without servicing requests |

## Cross-link evidence

The full opt-in Main_MiSTer source overlay linked with the official
ARM GCC 10.2.1; the final gate refinement was rebuilt and linked
again. Both the application and trusted launcher were identified as
32-bit ARM EABI5 executables. No hardware executable was run.

## Remaining boundary

The quiescent check is an admission guard, **not** whole-application
serialization. In particular, the cached GPO value can be stale during
legacy fast writes and a foreign thread could access the port between
a check and a write. A future integration must protect all legacy
access paths and qualify reset, clock and actual device ownership
before enabling the explicit activation entry point.
