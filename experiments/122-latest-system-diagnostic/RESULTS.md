# 122 · Results: latest autonomous diagnostic and structural gate

![Actual latest diagnostic PASS screen from pinned HPS simulation](captured-pass.png)

| Repeated autonomous RTL test | Both runs |
|---|---:|
| Fabric clocks to autonomous verdict | 2,650,409 |
| Original CPU boot slices | 105 |
| Modeled virtual master ticks | 1,707,166 |
| Physical memory word inspections | 131,648 |
| Total confirmed stereo samples | 990 |
| Confirmed nonzero stereo pairs | 66 |
| Full physical-state replay signature | D5D7056A |
| Independent Snes9x PCM signature | FF063663 |

The entire autonomous diagnostic runs with a synchronous original-ROM
adapter and synchronous frame-tagged PCM buffer. It loads the original
[Study 121](../121-snes-live-voice) non-musical diagnostic program,
boots the original CPU/APU path, submits a pressed speculative branch,
rewinds, runs a silent alternative, rewinds again and replays the press.
The entire CPU/device checkpoint compares exactly, and the complete
65,824-word physical memory is hashed before and after replay.
Only the confirmed PCM is accumulated, using the signature derived
independently from Snes9x's 66 exact aligned nonzero stereo pairs in
Study 121.

Two reset runs have identical counters and signatures. A separately
parameterized diagnostic with an incorrect expected independent PCM
signature FF063662 must fail after the **same complete 2,650,409-clock
run**, not due to an unrelated setup failure. The tests explicitly
check the actual observed FF063663 signature and full physical scan
count in that negative case.

The structural-friendly variant changes checkpoint restores in the
APU and HDMA from mixed nonblocking concatenations to explicit
equivalent fields, preserving ordering and bit positions, and
initializes an HDMA combinational loop index. These changes resolve
synthesis frontend and latch-admission concerns rather than altering
behavior. The synchronous PCM output holds a registered sample until
ack; its confirmed ordering and final signatures survive the extra
fabric response latency.

## Structural Cyclone V result

Yosys 0.52 maps the standalone autonomous diagnostic with no I/O
buffers or global clock insertion. The command is
`synth_intel_alm -family cyclonev -top snes_latest_diagnostic -noiopad -noclkbuf`,
followed by `check -assert`. The structural strongly-connected
component check reports zero logic loops.

| Native primitive count | Result |
|---|---:|
| ALUT primitives (including arithmetic) | 18,438 |
| Flip-flops | 10,592 |
| M10K primitives | 338 |
| MLAB primitives | 2,467 |
| 18×18 multiplier primitives | 8 |

![Measured structural resource inventory and independent signatures](evidence.svg)

[Machine-readable synthesis result](synthesis.json). These are
abstract mapped native cells, **not physical ALM utilization, physical
MLAB block count, fit, slack or fmax**. The standalone autonomous logic
does not include the official HPS/video framework in these counts.
No placed routing database or bitstream was generated.

## Official source preparation and interface

The latest source project verifies all 78 SHA-256 entries from the
pinned official template revision, preserves 75 files byte-for-byte,
adds 27 original inputs including the generated ROM, and signs the
105 input files by hash. The original framework pin and timing
assignments, target device, 50 MHz clock and multicorner policy remain
intact. Preparation rejects both an existing output directory and an
already modified template used as input. The official vendor build
version gate is reused; source preparation does not invoke Quartus.

The prepared source list is elaborated against actual pinned
`hps_io.sv`, both normally and with the optional dual SDRAM and
framebuffer interfaces enabled. The board-facing evaluation wrapper
deliberately emits only a telemetry raster and PASS LED. Physical
audio is muted, DDRAM requests are disabled, SDRAM and SD pins are
high impedance, and the unused HPS extension/gamma selectors are
deasserted. The actual HPS menu string and ordinary reply protocol
are checked and menu reset clears the PASS verdict. The actual pinned HPS
wrapper passed after 2,650,413 clocks, 4,200,052 interface checks and
307,200 active pixels. The full 420,000-pixel raster contains 50,400
horizontal-sync and 1,600 vertical-sync samples. The captured PASS
screenshot is the real RGB output of this simulation.

## Remaining gates

This diagnostic closes a substantial repeatable Linux/structural
milestone, not a complete SNES core. The current latest source
project has not passed official Quartus fitting or a real 50 MHz
timing report. The smaller [099 diagnostic](../099-mister-65c816-diagnostic)
remains the first recommended physical test, and the larger latest
candidate has its own separate fitting/review requirements. The
[prehardware handoff](HANDOFF.md) enumerates exact build, timing,
physical safety and production compatibility gates. No hardware
programming is authorized by any result here.
