# 040 · GP netplay outage recovery — results

![Temporary network outage recovery and permanent loss termination](evidence.svg)

The 038 end-to-end GP netplay host now selects the existing 020 recovery and
abort scenarios without changing the scheduler or oracle. Temporary blackout
drops **all** packets for 1.5 seconds after gameplay begins. Permanent
blackout forces each peer to stop after the bounded idle timeout.

## Native Linux and emulated ARMv7 trials

| Measured trial | Native recovery | Native abort | ARM recovery | ARM abort |
|---|---:|---:|---:|---:|
| Blackout packets dropped | 1,286 | 2,467 | 1,288 | 2,397 |
| Acknowledged GP segments | 10,366 | 4,048 | 10,050 | 3,896 |
| Uncertain raw GP receipts recovered | 2,214 | 865 | 2,149 | 832 |
| Exact checkpoints | 12 | 4 | 12 | 4 |
| Exact RAM words | 49,152 | 16,384 | 49,152 | 16,384 |
| Exact pixels | 230,400 | 76,800 | 230,400 | 76,800 |
| Exact PCM samples | 7,168 | 2,816 | 7,168 | 2,816 |

Both temporary outages recovered to frame 24, fully confirmed and
acknowledged by both peers. Both permanent-loss trials in the table terminated at
confirmed frame 8 with no additional simulation steps after abort.
All four trials stayed within the original four-frame speculation and
unacknowledged-command limits. Neither recovering nor aborting peer executed
any steps after the first second of the blackout until connectivity
returned (or the session terminated).

The native and QEMU Cortex-A9 runs reuse the same deterministic inputs and
state/output oracle. Wall-clock scheduling, retries, abort frontiers and packet counts may
vary; a native regression repeat terminated one peer at confirmed frame 7
and the other at frame 8, still within the same bounds and with exact
checkpoints. The verified state, output comparisons and bounds are the invariants.
The host CPU execution and RTL remain simulated; no board was programmed.
