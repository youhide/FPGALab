# Study 018 · Rust Mailbox Driver

A Rust host issued every execution, correction, confirmation and render command through the synthesizable study 017 mailbox. The driver recovered from deliberately missing requests and receipts at the transport abstraction boundary, without re-executing a completed sequence.

![Rust host, transport fault injection and live RTL](architecture.svg)

## Measured outcomes

The test drove 24 logical frames in six local four-frame windows; corrected player inputs arrived after speculative execution. All final register, RAM, raster and audio observations matched the independent Rust reference.

| Metric | Observed |
|---|---:|
| Logical frames | 24 |
| Completed command sequences | 78 |
| Late input corrections | 21 |
| Exact register checkpoints | 6 |
| Exact 32-bit RAM words | 24,576 |
| Exact display pixels | 115,200 |
| Exact tagged PCM samples | 3,200 |
| Actual RTL bus reads | 9,268 |
| Actual RTL bus writes | 389 |
| RTL bus errors | 0 |

| Transport fault | Observed |
|---|---:|
| Doorbell issued to RTL, receipt withheld | 52 |
| Doorbell skipped before reaching RTL | 26 |
| Read receipts withheld | 193 |
| Staging-write receipts withheld | 25 |
| Retried operations | 296 |

![Measured retry categories](retries.svg)

Every one of the 78 command sequences experienced either a skipped first doorbell or a withheld first doorbell receipt. The Rust driver retried the same sequence and consumed exactly one completion. A fifth speculative step, a speculative render, and a correction behind the confirmed frontier were rejected rather than silently accepted. Because the entire read/write response is consumed by the test bridge before the transport withholds it from the driver, faults are intentionally modeled at the bus abstraction boundary, not by corrupting the simulator's stdin/stdout protocol.

## Captured output

![Actual confirmed raster produced by the live RTL controlled from Rust](confirmed.png)

The native final raster is enlarged from 160×120 with nearest-neighbor scaling. Diagnostic full RAM reads and capture commands exist only in the test bridge; they are not part of the production mailbox register map.

## Error handling

Four host-only tests verify sequence wrap with a lost completion, refusal to take over an unknown active command, timeout poisoning and reset poisoning. Invalid typed controller arguments are rejected locally before any bus write. Once an operation cannot be resolved safely, no new command is issued by that driver.

## Limitations

The driver uses a line-oriented simulator transport and has not been tested against a physical register bus. An attached host must be the sole mailbox master. The driver detects explicit reset or an observed protocol mismatch, but cannot prove a reset did not occur if a physical adapter hides it. The poll limit is a logical count rather than a wall-clock deadline; a real transport must independently bound each read/write and report its reset epoch. The reference program is an original experimental ISA workload, not a commercial console or game. No physical timing or network latency is claimed.
