# 047 · Paced mailbox polling — results

![Baseline and adaptive polling comparison](evidence.svg)

Study 046 identified excessive mailbox status polling when real-time-paced
audio held the confirmation path busy. This experiment leaves the
confirmed-audio pacer, sequence numbers, GP segments, extension framing,
and command driver unchanged. A lightweight Rust wrapper waits only after
a busy status read, starting at 2 microseconds and doubling to a 128
microsecond ceiling. A successful nonbusy status or doorbell resets the
backoff.

Three direct tests verify bounded exponential backoff, reset of the delay,
no waiting for unrelated registers, propagation of underlying errors and
rejection of invalid wait bounds.

The real pinned hps_io simulation executed the same 12-command sequence
and exact final checkpoint as 046. The simulator advances the 50 MHz
modeled clock during waits; a future platform adapter may implement elapsed
time differently.

| Quantity | 046 immediate polling | 047 adaptive polling |
|---|---:|---:|
| UIO frames | 55,113 | **2,296** |
| RTL mailbox reads | 8,867 | **323** |
| RTL mailbox writes | 48 | 48 |
| Recovered uncertain extension receipts | 3,241 | 135 |
| Explicit progress waits | 0 | 117 |
| Nominal simulated wait time | 0 | 10,620 µs |

The measured frame count fell by 95.8%, and the read count by 96.4%.
The write count and exact corrected state remained unchanged. This is a
control-traffic improvement, not a physical throughput or wall-clock
performance benchmark. The underlying driver still enforces bounded polls
and the same error semantics; the wrapper does not guess command completion.

No actual HPS/ARM register access, OS scheduling or device programming was
performed.
