# 057 · Versioned transaction trailer — results

![Version 2 transaction boundary evidence](evidence.svg)

## Finding

The old Rust codec accepted a three-word all-zero write response as
success, and interpreted an all-zero read response as the value zero.
The new unit test reproduces both outcomes using a simulated
unclaimed-bus response. The 056 reset fence prevents a stale frame from
publishing, but that alone cannot tell the old host that its transaction
was refused.

Version 2 requires matching nonzero operation and completion markers.
The write now stages both payload words but publishes only when the final
trailer is accepted. The read snapshots once and certifies completion with
the same end marker. The existing reset fence, bundled payload-before-toggle,
cached read and duplicate-publication logic are retained. An exact retry
of a completed GP publication is idempotent.

| Transaction | Request words, hexadecimal | Response |
|---|---|---|
| Identity | F6A0, 0000 | 464C, 0002 |
| Write | F6A1, low, high, 5AA5 | 4C57, 0000, 0000, 434D |
| Read | F6A2, 0000, 0000, 5AA5 | 4C52, low, high, 434D |

An explicitly rejected write returns E001 instead of completion.
A malformed trailer returns E002. A wrong marker or interrupted
response poisons the v2 Rust port; it cannot be reused by the old GP
session. The exclusive owner always releases its selected bus session
after a successful acquisition, including transfer failure. It rejects
legacy three-word write/read frames before selecting the bus.

## Verification

| Check | Observed result |
|---|---:|
| Rust codec and serialized-owner unit cases | 10 passed |
| Direct bridge test | 96 resets, 288 stale words ignored |
| Actual pinned hps_io with console wrapper | 96 resets, 288 stale words ignored |
| Two RTL configurations combined | 96 truncated and 96 malformed writes refused |
| Two RTL configurations combined | 96 fresh writes, 96 idempotent retries, 96 atomic reads |
| Full Rust v2 host command path | 12 commands with the exact corrected checkpoint |
| Actual hps_io serialized sessions | 2,279 |
| Actual GP operations | 322 reads / 48 writes |
| Uncertain word receipts recovered | 113 |

The prepared project reuses the verified upstream manifest and replaces
only the extension source with the v2 hash. All 18 local source hashes
matched the final manifest. The actual hps_io testbench executes the
prepared replacement and the version-aware Rust host. The full command
sequence yields registers `[4,17,4,15,0,0xdaa66d2c,34,0]`.

The v2 identity is deliberately incompatible with the previous host.
The additional word costs transport traffic in exchange for explicit
completion; this experiment does not claim an improvement in raw
throughput.

## Boundaries

Markers detect missing/incorrect transaction replies in the tested
failure model, not arbitrary electrical corruption or malicious hardware.
A reset after the trailer has been accepted but before the host learns
the outcome still requires the platform owner to report the reset and
invalidate the entire session. No command-level rollback across physical
reset is claimed. Actual Main_MiSTer lifecycle integration and full
platform fitting are still prerequisites. No hardware was accessed.
