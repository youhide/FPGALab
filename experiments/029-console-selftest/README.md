# 029 · Autonomous Console Self-Test

A board-neutral RTL test sequencer runs the original pooled console without
an external host: speculative commands, rollback, confirmation, and verified
audio/video output. It exercises the same CPU and four-page undo pool as
[022](../022-bounded-console-pool/README.md).

![Confirmed image rendered by the simulated console](confirmed.svg)

## Reproduce

```sh
bash test.sh
CAPTURE_PATH=/tmp/console-pixels.txt bash test.sh
python3 tests/capture_svg.py /tmp/console-pixels.txt /tmp/console-frame.svg
```

The test regenerates its expected register snapshots and output digests from
the independent Python CPU oracle. The simulation additionally validates
every memory word at both rollback barriers, each emitted PCM sample, and
each pixel of the confirmed final frame individually. It repeats the whole
scenario after reset and injects a deliberate oracle mismatch to exercise
the sticky failure verdict.

Optional offline place-and-route uses the pinned toolchain from [027](../027-open-cyclonev/README.md):

```sh
bash route.sh /tmp/console-route
```

The LED probe is not a physical video or audio output. No FPGA is programmed.
See [RESULTS.md](RESULTS.md).
