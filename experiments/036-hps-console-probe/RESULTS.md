# 036 · Integrated HPS console probe — results

This experiment routes a single design containing the actual HPS GP hard
primitive, GP segment adapter, original transactional mailbox, pooled
rollback console, multi-stage CPU, confirmed audio and raster logic. The
observation mux is a diagnostic output on LED signals; no HDMI, VGA or
physical audio interface is present.

## Linux behavioral wrapper test

The same top used for synthesis is simulated with a behavioral replacement
for the hard primitive. The host drives its 32-bit GP word interface, issues
a step, confirms the resulting frame and requests a render. The expected
state and output come from the independent 013 CPU reference:

| Exact result | Count |
|---|---:|
| GP segments | 96 |
| Mailbox bus operations | 48 |
| Register snapshot words | 8 |
| Confirmed pixels | 19,200 |
| Confirmed PCM samples | 256 |
| Observation mux comparisons | 2,048 |

This verifies the connected RTL wrapper, not the physical HPS crossing.
The separate 035 study exercises two netplay peers through the same
transport and mailbox.

## Open-flow route

![HPS-integrated console probe and timing comparison](evidence.svg)

| Timing-driven rip-up | Placement | Routed | Final | Exit |
|---|---:|---:|---:|---:|
| Seed 3 | 71.28 MHz | 56.15 MHz | **52.37 MHz** | 0 |
| Seed 1 | 65.31 MHz | 50.27 MHz | **48.12 MHz** | 1 |

The seed 3 route passed every reported 50 MHz check with a modeled margin
of 4.7%. A fresh synthesis and route reproduced the mapped netlist and
accepted candidate byte-for-byte, including the same timing figures.
Seed 1 was rejected and its candidate deleted. No timing failures are waived.

| Packed resource | Used |
|---|---:|
| MISTRAL_COMB | 5,380 |
| MISTRAL_FF | 3,062 |
| MISTRAL_M10K | 57 |
| MISTRAL_IO | 14 |
| HPS GP hard primitive | 1 |

The [measurements](measurements.json) record the actual route decisions and
the accepted local hash.

A modeled synchronous 52.37 MHz clock does not establish physical
asynchronous GP timing, HPS lifecycle, complete board electrical constraints,
PLL/HDMI support or full MiSTer framework integration. The candidate is
offline-only and not distributed. No device was programmed.
