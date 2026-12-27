# 033 · Staged restore validation — results

A core response now enters private working state on its handshake. The next
stage validates the expected frame and error; restore data is compared in
32-bit words and the per-word mismatch flags are registered. A subsequent
stage verifies those flags. Only a successful result proceeds to replay or
the original memory commit path. The existing public checkpoint remains
stable during the whole operation.

## Linux validation

| Test | Verified result |
|---|---|
| Autonomous console, two runs | 50 commands; 16,384 RAM words; 38,400 pixels; 3,328 PCM samples |
| Registered command monitor | 50 captures; 20,304 stable ISSUE/WAIT cycles |
| 128-bit register/memory oracle | 55 successful commands, 4 rejected/faulted, 61 register comparisons and 249,856 RAM-word comparisons |
| 256-bit response fault harness | Each of eight independently corrupted restore words and one explicit response error faulted without changing the public checkpoint |
| Two live RTL peers over UDP | 12 exact state checkpoints, 49,152 RAM words, 230,400 pixels and 7,168 PCM samples |

The command sequence now takes 14,315 clocks (56 more than 031) and the full
diagnostic still takes 77,796 clocks. The same output digests and final
confirmed raster are retained.

![Identical confirmed raster generated in the previous experiment](../029-console-selftest/confirmed.svg)

Failures are quarantined; private working state is not necessarily valid
after a fault and must not be used until coordinated reset. The test does
not claim that an interrupted restore can resume without recovery.

## Offline timing

![Functional success and timing regression](evidence.svg)

| Timing stage | 031 registered command | 033 staged restore |
|---|---:|---:|
| Placement | 76.94 MHz | 65.48 MHz |
| Routed | 52.52 MHz | 39.00 MHz |
| Final | 48.33 MHz | 38.29 MHz |
| Router exit | 1 | 1 |

Same device, seed 1, 50 MHz constraint and pinned toolchain. Packed
resources are 4,984 MISTRAL_COMB, 2,632 MISTRAL_FF, 57 MISTRAL_M10K and 14
MISTRAL_IO. The staged variant improves fault isolation test granularity
but **does not improve timing in the measured placement**. The
intermediate route's critical path moved from restore data to the controller
phase and confirmation-state enable, with 3.45 ns logic and 22.19 ns routing.

The result underlines that local RTL pipelining alone does not guarantee a
better placement of the integrated system. The faster 031 candidate remains
the best model result for this console. Both variants are below the target;
the candidate was deleted. See [measurements.json](measurements.json).

No physical board programming or hardware qualification was performed.
