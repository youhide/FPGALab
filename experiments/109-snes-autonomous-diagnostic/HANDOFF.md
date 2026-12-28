# Prehardware entry gates

## Ready now (reproducible Linux evidence)

- Original 65C816 instruction behavior in the studied
  subset, autonomous rollback, canonical memory journal,
  bounded DMA, virtual external timing and corrected
  controller input replay are demonstrable without a
  commercial ROM, external hardware or service.
- The latest portable autonomous diagnostic completes
  four full canonical-memory comparisons, with two
  repeatable reset-to-verdict runs and an explicitly
  rejected bad oracle.
- The complete Study 109 standalone structural island
  maps to Cyclone V logic, registers and block memory.
  Native resource counts are not physical utilization.
- The separately pinned [Study 099 official MiSTer
  framework diagnostic](../099-mister-65c816-diagnostic/README.md)
  is a smaller, source-prepared first-board evaluation
  project. Its interface/raster/HPS tests and build
  version/manifest guards are already measured.
  It is a different design from Study 109.

## Board qualification (blocked on vendor build)

1. Obtain the official Quartus Prime Lite/Standard
   17.0.2 Build 602 plus Cyclone V support through the
   vendor. Do not rely on an unverified redistribution.
2. Recreate the pinned Study 099 source-only project
   outside the lab tree, with its checked template
   revision, exact device 5CSEBA6U23I7, board clocks,
   original pin standards and source manifest.
3. Compile using the version-checked Study 099
   `build.py` entry point. Verify project/source
   inventory, fitter success, TimeQuest multicorner
   setup/hold/recovery/removal, all declared clocks,
   unconstrained paths, pin and I/O voltage standards,
   reset synchronization, interfaces and PLL configuration.
4. Only after review of the actual vendor reports,
   separately authorize a physical test on one MiSTer.
   Begin with the smallest autonomous 099 diagnostic,
   confirm video PASS, expected telemetry and a menu
   reset/repeat. Use a known recovery path to the existing
   trusted core. Do not test network/ROM/game data first.
5. A larger Study 109 board adapter must then be prepared,
   simulated and vendor-fitted separately; the standalone
   structural island's diagnostic output ports are not
   board pin assignments and its resource counts are
   not a board-level fitting result. Never program its
   unqualified standalone mapped logic.

No raw programming image, programming command or
board action is part of this handoff. No physical
programming is authorized by a Linux result.

## Separate production-console gates (not a pretext to
skip first-board validation)

The lab's first-board test and a playable SNES core are
different milestones. Production still requires a
cycle-level 5A22 CPU and memory implementation, including
the disputed emulation direct-page indirect-X boundary,
actual internal/dummy cycles, interrupt sampling and
refresh; true PPU raster/timebase, scrolling, sprites,
VRAM/CGRAM read behavior and bus contention; DMA/HDMA
timing and complete supported paths; SPC700/APU and DSP;
complete cartridge decode and ROM identity; renderer and
DMA arbitration, frame-level admission and confirmed
output; network host protocol bound to the new complete
checkpoint and secure session identity. These are
substantial engineering tasks, not proved by the
bounded diagnostic or source preparation.

The next physical milestone can validate the basic
rollback and board path without waiting for every
production-console feature. The current limiting
step for that milestone is obtaining and qualifying
the official vendor build, not purchasing an additional
MiSTer.
