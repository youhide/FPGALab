# 034 · Timing-driven routing — results

The functional design is exactly the 031 console: original multi-stage CPU,
pooled memory rollback, transactional confirmation and registered autonomous
sequencer. There are no RTL changes, timing exceptions or waived timing
failures. Only nextpnr placement/routing switches and seeds change.

![Timing-driven route comparison](evidence.svg)

## Routing results — 50 MHz target

| Setting | Seed | Placement | Routed | Final | Exit |
|---|---:|---:|---:|---:|---:|
| Default (031) | 1 | 76.94 | 52.52 | 48.33 | 1 |
| Timing weight 20 | 1 | 73.17 | 50.49 | 46.48 | 1 |
| Timing-driven rip-up | 1 | 76.94 | 54.39 | **50.19** | 0 |
| Rip-up + timing weight 20 | 1 | 73.17 | 53.38 | 49.14 | 1 |
| Timing-driven rip-up | 3 | 72.58 | 59.15 | **55.56** | 0 |

All values are modeled MHz. Both successful placements passed every reported
50 MHz check and returned zero. The best candidate's final reported margin
is 11.1% above the 50 MHz target, versus only 0.38% for the first accepted
placement. The three failed candidates were rejected.

The resource mapping is unchanged: 4,970 MISTRAL_COMB, 2,589 MISTRAL_FF,
57 MISTRAL_M10K and 14 MISTRAL_IO. Placement/routing buffer counts differ.
The complete [measurements](measurements.json) retain each seed, setting,
timing stage, exit code and local accepted candidate hash.

## Reproduction

A fresh run of the entire synthesis and route script for the rip-up seed 1
candidate produced an identical synthesized JSON, identical frequencies
and byte-identical RBF hash.

A fresh full synthesis and route of the best seed 3 placement also reproduced the same synthesized JSON, all three timing results, and the accepted RBF byte-for-byte. Both accepted candidates therefore have independent exact repeats.

## Qualification boundary

Timing-driven rip-up is an experimental switch in the pinned nextpnr
backend. This is a successful **offline model** for the integrated original
console, not verified silicon timing. No electrical signoff, actual
FPGA programming, full board scaffold, PLL/HPS/HDMI integration or physical
clock measurement has been performed. Physical testing remains separate.
