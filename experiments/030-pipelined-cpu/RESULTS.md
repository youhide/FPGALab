# 030 · Multi-stage CPU — results

The original integrated console's routed critical path in 029 began at the
program counter and ended at a CPU general-purpose register. This study
separates the ROM fetch, decode/operand capture, ALU execution and register
commit. Unlike an overlapping pipeline, one instruction remains in flight
at a time; no speculative architectural state is exposed.

## Functional equivalence

The replacement CPU uses the identical transactional interface, 256-bit
register layout, instruction ROM, memory protocol and instruction budget.
Restore occurs only at transaction boundaries. The test's instruction timer
therefore remains independent of the number of implementation clocks.

| Test | Verified result |
|---|---|
| Autonomous console (2 reset-separated runs) | 50 commands, 16,384 exact RAM words, 38,400 exact pixels, 3,328 exact PCM samples, both fault cases |
| Independent Rust instruction oracle | 75 commands, 75 register checks, 307,200 exact RAM words, 128 CPU loads, 4,064 undo words |
| Read fault | Quarantined before publication |
| Two live RTL peers over UDP | 12 exact checkpoints, 49,152 RAM words, 230,400 pixels, 7,168 PCM samples |

The simulator-produced raster matched 029 byte-for-byte.

![The same confirmed raster from 029](../029-console-selftest/confirmed.svg)

| Autonomous cycle count | Direct CPU | Multi-stage CPU |
|---|---:|---:|
| Through command sequence | 13,732 | 14,239 |
| Full diagnostic including raster | 77,796 | 77,796 |

The command sequence takes 507 additional clocks (3.69%); the complete
diagnostic ends at the same raster boundary. The cycle count is a measured
simulation result for this workload, not general instruction throughput.

## Offline route evaluation

![Measured comparison of the direct and multi-stage CPU](evidence.svg)

| Timing stage | Direct CPU | Multi-stage CPU |
|---|---:|---:|
| Placement | 68.60 MHz | 77.46 MHz |
| Routed | 42.62 MHz | 47.09 MHz |
| Final | 41.06 MHz | 45.23 MHz |
| Router exit | 1 | 1 |

The same exact Cyclone V device, 50 MHz constraint, seed 1 and pinned tools
are used. The resulting final model improves by 10.2% but still misses the
target. A fresh route of the same synthesized netlist reproduced the final
frequency. The candidate is rejected and deleted. This is not physical
timing qualification.

| Packed resource | Direct CPU | Multi-stage CPU |
|---|---:|---:|
| MISTRAL_COMB | 4,945 | 4,973 |
| MISTRAL_FF | 2,430 | 2,543 |
| MISTRAL_M10K | 57 | 57 |
| MISTRAL_IO | 14 | 14 |

The intermediate route report now traces its critical path from the
autonomous command index to a restore-control register enable. Logic delay
was 3.08 ns, routing delay 18.15 ns, versus 4.04 ns and 19.42 ns in 029.
This motivates another transaction boundary on the autonomous command
source. These are backend timing-model reports, not measured silicon delays.

[Machine-readable result](measurements.json). The 30-study Linux regression
passed. No physical hardware was programmed or bitstream distributed.
