# 059 · Version 2 network console — results

![Integrated v2 console measurements](evidence.svg)

## Scope

Two real RTL simulator processes run the pooled CPU, memory rollback,
scaled presenter, paced PCM output and pinned upstream hps_io. Each
independent Rust host uses the version-2 extension, exclusive serialized
UIO, lifecycle guard and bounded mailbox driver. The 054 OS-random
authenticated bootstrap agrees on the compiled image identity. The 055
progress-based network owner admits only authenticated input and does not
renew the idle deadline for a repeated current-epoch input. The same
network relay injects loss, delay, duplication, wrong tags, stale epochs
and authentic old input during outages.

After a confirmed checkpoint the test-only diagnostic path waits for the
actual presenter front-bank tag and compares all 19,200 logical source
pixels directly from that published memory bank. It reads the complete
4,096-word RAM and records PCM only on the paced sample-ready handshake,
checking each sample against its accepted confirmed audio event. These
are real simulated circuit observations, not software-rendered surrogate
frames. Full 640×480 scanout geometry was separately verified in 041, 045
and 056; this run compares the source bank and PCM, not every upscaled
pixel or analog output.

## Native Linux results with actual pinned hps_io

| Scenario | Exclusive UIO sessions | Uncertain word receipts recovered | Exact checkpoints |
|---|---:|---:|---:|
| Normal, paced | 25,751 | 1,286 | 12 |
| Recovering outage, paced | 26,613 | 1,329 | 12 |
| Permanent outage, paced | 9,924 | 495 | 4 |

Across these three representative runs, 28 captured checkpoints matched
the independent oracle, including 114,688 RAM words, 537,600 source
pixels and 17,152 paced PCM samples. All 62,288 selected UIO sessions
were released; 3,110 uncertain word receipts were recovered. 7,046
current-epoch replays were injected during the recovering and permanent
outages. Merely authentic packets did not substitute for progress.

Both normal and recovering peers completed frame 24; the recovering
relay dropped all genuine traffic for 1.5 seconds. The permanent-loss
fixture stopped at confirmed frame 8 in both peers, retaining bounded
speculation and never stepping after local abort. Buffered inputs may
still permit a few steps during loss; the hard four-frame cap remains
the safety property.

## Adaptive polling comparison

| Normal run | Exclusive sessions | GP reads | GP writes |
|---|---:|---:|---:|
| Tight polling | 502,983 | 81,047 | 687 |
| Adaptive 2–128 microsecond nominal waiting | 25,751 | 3,510 | 674 |

The observed paced session count was roughly 94.9% lower. Both normal
runs produced all 12 exact checkpoints. The fault schedules and Linux
thread timing differ in actual packet/command counts, so this is a
representative integration comparison, not a statistical benchmark of
hardware latency. The optional unpaced configuration preserves the
baseline polling path. The default always uses adaptive polling.

## Fixture timing and limitations

Full source-bank publication and paced-audio diagnostics consume
substantial simulator wall time. The initial shortened idle watchdog
could expire while a peer was blocked by the observation fixture even
during a recovering scenario. The final recovery/abort tests use a
45-second **simulation fixture** watchdog and 300-second global bound;
the small raw-GP 055 test independently verifies the 3-second deadline.
The final permanent-outage test aborts based on last progress, not the
blackout start. Do not interpret Linux simulator wall time or the
expanded test watchdog as a proposed device latency/timeout.

The supplied lifecycle guard's generation is constant during each
gameplay trial; actual explicit reset cases remain the separately
verified 058 experiment. The complete board framework fitting, platform
owner integration, physical CDC/electrical behavior and on-device
acceptance remain unqualified. No device was accessed or programmed.
