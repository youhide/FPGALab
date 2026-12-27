# Study 027 · Open Cyclone V Flow

The stable nextpnr 0.11.1 source release and its recommended Mistral branch were built on Linux without Quartus. The exact DE10-Nano/MiSTer device, `5CSEBA6U23I7`, accepted placement, routing and RBF serialization for both an original counter and the original autonomous Study 023 rollback tester.

![Open flow measurements](evidence.svg)

## Measured experimental tool results

| Measure | Counter | Rollback tester |
|---|---:|---:|
| Post-route clock model, MHz | 273.075 | 73.954 |
| Requested clock, MHz | 50 | 50 |
| MISTRAL_COMB sites used | 19 | 1,138 |
| MISTRAL_FF sites used | 16 | 663 |
| MISTRAL_M10K sites used | 0 | 2 |
| Constrained I/O sites used | 2 | 4 |
| RBF bytes | 7,007,204 | 7,007,204 |
| Route checker / output generation | Completed | Completed |
| Identical SHA-256 in two separate builds, seed 1 | Yes | Yes |

The backend imported 2,739,969 wires and 25,465,239 programmable interconnect points for the selected device. Router2 completed, then router1 checked route legality. Every named clock, board button and LED location was recognized at the constraint-loading stage. The 50 MHz requirement passed in the backend's post-route timing model for each design. These are backend-specific site counts, **not Quartus-fitted ALM totals or independently measured electrical timing**.

Two independent invocations (initial manual smoke runs and the scripted reproduction) produced byte-identical RBF files for each design. [Machine-readable measurements](measurements.json) include the complete SHA-256 for each *local* bitstream. Different seeds or tool versions may change the bitstream. Full logs, binaries, private build paths and RBF files are intentionally not committed.

## Functional evidence

The Icarus wrapper test observed two successful reset-separated executions of the unchanged autonomous tester: 196 checked commands, 24 restores and 12 expected rejections each, with exact final checkpoint `000000000000010314102606000000a0`. The same test checked 69,546 counter clock edges. These checks are RTL simulation, not verification of the emitted bitstream. Existing experiments independently exercise the underlying rollback controller and oracle.

## Build and scope limitations

The toolchain was compiled from two pinned upstream archives rather than using a redistributed vendor binary. Parallel routing-database generation exhausted the host's memory; retrying with one build job completed. The CMake configure and compiler build therefore require a suitable memory budget or a serialized build.

The open backend is explicitly experimental. This study did **not** compile the complete external MiSTer framework, HPS interface, HDMI, PLLs, SDRAM, or the integrated network console. The minimal probes use board pin locations and stated I/O standards from the pinned template, but this does not establish that the backend correctly applies all electrical constraints, configuration settings or startup requirements. Do not load either RBF on a board. A hardware-safe acceptance procedure requires verification of those settings and an explicitly authorized first physical test.

The full official Quartus project from Study 025 remains unverified. The experimental open flow is a separate line of research, not a drop-in Quartus replacement.
