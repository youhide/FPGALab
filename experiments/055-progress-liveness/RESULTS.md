# 055 · Progress-based session liveness — results

![Current-epoch replay liveness verification](evidence.svg)

## Finding

A previously valid packet can retain a valid MAC while no longer
contributing to game progress. The 052 loop reset its idle timer on
duplicates, ACK-only and stale/future packets. Continuous replay of an
authentic current-epoch frame-zero packet during a real outage therefore
prevented the game from expiring.

The corrected policy updates liveness only when the bounded input window
accepts a new input or its cumulative peer acknowledgment increases.
A duplicate packet that carries a genuinely newer acknowledgment is
still progress; a repetitive or old acknowledgment is not. Incorrectly
authenticated traffic is rejected earlier at the wire boundary.

The separate negative fixture restores the old timer update clause
and intentionally expects failure. A watchdog detected that authenticated
replay prolonged the idle session beyond its 3-second limit plus
700 ms allowance, and terminated the isolated test. The command
`bash test-negative.sh` passed by observing that specific failure,
not a generic nonzero exit.

## Representative native Linux run

Three Rust policy unit tests passed, covering new input, repeated and advancing ACKs, invalid/conflicting receipts and backward ACK values.

| Scenario | Authentic current-epoch replays injected during outage | Processed authentic datagrams without progress | Exact checkpoints |
|---|---:|---:|---:|
| Normal | 0 | 1,307 | 12 |
| Recovery | 254 | 1,281 | 12 |
| Permanent loss | 485 | 893 | 4 |

The relay retains authentic frame-zero datagrams in each direction and
includes them during complete loss of new traffic, alongside the
previously tested wrong tags and stale epochs. These locally injected
datagrams do not require the session secret to be recomputed. No actual
network service is targeted.

Across the three scenarios, 28 reference checkpoints, 114,688 RAM
words, 537,600 pixels and 17,152 PCM samples matched. Normal and
recovering peers both reached frame 24; the permanent outage began at
2,090 ms, and peers stopped at 5,092/4,658 ms. The deadline starts at
the last **progress** before the outage, so the measured abort can occur
less than 3 seconds after blackout begins. After abort neither core
advanced further. The four-frame cap held throughout.

## Limits

The fix distinguishes authenticated activity from useful game progress,
not all application liveness conditions. It is not a general
denial-of-service defense, and deliberate pause/spectator semantics
would need their own negotiated liveness rules. It does not prove
physical network or hardware behavior. The source changes are isolated
to this experiment so previous measurements remain reproducible.
