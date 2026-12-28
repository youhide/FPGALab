# 099 · MiSTer 65C816 autonomous diagnostic

![65C816 PASS screen from actual pinned HPS I/O RTL simulation](captured-pass.png)

A distinct board-facing evaluation project for the latest
65C816 CPU and rollback system from Study 098. Unlike the older
v3 owner/mailbox candidate, this diagnostic runs autonomously
and needs no host program, network, ROM, storage or external
RAM. It renders the verified command/correction/refusal counts
and complete expected/observed CPU and frame checkpoints through
the standard MiSTer framework. An intentionally bad oracle
still fails in simulation.

![Board-facing diagnostic architecture](evidence.svg)

The separately supplied, exactly pinned MiSTer
[template revision](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e)
retains its device, I/O pin tables, root clocks, SDRAM/analog
assignments and board-framework SDC. The original diagnostic
and raster use the existing `FPGA_CLK2_50` clock, PIN_Y13 at
50 MHz. Pixel enable divides by two without introducing an
additional clock domain. The board reset asserts asynchronously
and releases synchronously; the ordinary HPS menu reset restarts
the diagnostic without restarting the raster. Unused HPS
extension reply selector, gamma capability and storage/memory
interfaces are explicitly inactive.

## Reproduce the Linux tests

```sh
bash test.sh
# Also prepare the exact template and simulate its actual hps_io:
MISTER_TEMPLATE_DIR=/path/to/pinned/Template_MiSTer bash test.sh
# Optional capture (create this outside the lab first):
MISTER_TEMPLATE_DIR=/path/to/pinned/Template_MiSTer \
  CAPTURE_DIR=/path/to/existing/local-output bash test.sh
# Optional structural synthesis of only the diagnostic/raster:
bash synth.sh
```

The default run uses a declared-interface stand-in. When the exact
template is supplied, both the copied project source list and
actual pinned `hps_io` are elaborated. Both default and optional
port combinations are tested. Pixel captures are independently
compared to the complete expected RGB frame.

## Prepare the official vendor build

```sh
python3 build.py /path/to/pinned/Template_MiSTer /path/to/new/local-build
# After installing the official Quartus Prime Lite/Standard 17.0.2 Build 602
# with Cyclone V support, prepare a NEW output directory and compile:
python3 build.py /path/to/pinned/Template_MiSTer /path/to/new/local-build-2 \
  --quartus-sh /path/to/quartus/bin/quartus_sh
```

This source-only runner reuses Study 080's version gate, strict
input inventory, bounded process and output evidence checks.
The version check is not a substitute for obtaining the tool
from its official distributor. A successful compile alone does
not qualify programming. Review the complete fitter, TimeQuest
multi-corner setup/hold/recovery/removal and unconstrained-path
reports, fitted board pin and I/O bank standards, reset/CDC and
clock/PLL configuration before a separately authorized physical
test. This runner never launches a programming tool.

The standalone 098 routed diagnostic and this framework-facing
candidate are distinct. The complete official framework has not
been fitted or programmed; this is not a playable SNES core.

[Measured results and remaining qualification gates](RESULTS.md).
