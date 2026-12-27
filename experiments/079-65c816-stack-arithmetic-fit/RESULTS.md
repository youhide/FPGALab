# 079 · 65C816 stack and arithmetic offline fit — results

![Integrated probe and offline routing evidence](evidence.svg)

## Program and independent reference

Each frame executes nineteen instructions across banks zero and one:
JSR, PHX, PHA, JSL, a RAM load, SEC, binary SBC with the four-bit
combined input, CMP #0, BCS over a trap opcode, PHA, PLA, a RAM store,
RTL, PLA, PLX, RTS, live RAM readback, INX and BRA. A legal frame
writes thirteen bytes across the stack and counter page. The final
accumulator value comes from RAM, not from the host oracle.

The exact address gates were compared with independent inclusive
ranges over all 16,777,216 addresses. Only the page-one stack window
and the two-byte accumulator location may be written.

| Autonomous diagnostic | Observed per run |
|---|---:|
| Commands | 73 |
| Final published frame | 33 |
| Final accumulator/RAM low word | `c710` |
| Simulated clock edges to sticky PASS | 127,034 |
| Reset-separated runs | 2 |
| Wrong oracle | Sticky FAIL |

A second test ran two independent live circuits. The speculative peer
used incorrect remote inputs and repaired them through the journal.
It compared the full CPU checkpoints, saved stack values (including
the prior frame's accumulator), and live RAM against the expected
decrementing total.

| Two-peer rollback test | Observed |
|---|---:|
| Forward frames per peer | 128 |
| Late corrections | 128 |
| Historical frames replayed | 320 |
| Genuinely divergent speculative groups | 32 |
| Journal writes (golden + predicted/replay) | 1,664 + 5,824 |
| Exact RAM-word comparisons | 131,072 |
| Full-window/stale/invalid-floor refusals | 66 |
| Peak history pages per peer | 8 |
| Published state or RAM divergence | 0 |

Injected read and partial stack-write failures quarantined the
candidate state, and both consoles reset to the original state.

## Experimental Cyclone V route

Yosys and the pinned open backend targeted `5CSEBA6U23I7`, seed 1,
50 MHz. All modeled timing samples met the constraint.

| Modeled check | Observed |
|---|---:|
| Placement | 88.06 MHz |
| Routing | 64.73 MHz |
| Final signoff model | 64.55 MHz |
| Modeled combinational cells | 4,172 |
| Flip-flops | 1,790 |
| M10K | 17 |
| I/O sites | 4 |

The routing result is summarized in [measurements.json](measurements.json).
A separate second invocation reproduced both the complete measurement JSON
and the RBF byte-for-byte. See [repeat.json](repeat.json).
It is a standalone design, not a performance comparison against 075;
different logic changes placement and critical paths. The modeled
margin is 29.10% over 50 MHz. It does not establish clock stability,
physical timing or board safety.

The complete official MiSTer framework, HPS/PLL configuration,
electrical constraints and physical qualification remain separate
gates. No hardware was accessed, no board was programmed, and no
bitstream is committed.
