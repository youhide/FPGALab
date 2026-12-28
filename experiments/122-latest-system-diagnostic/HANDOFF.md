# Consolidated prehardware entry gate

## What is now reproducible without a physical console

- An original 65C816 program uploads and executes an original SPC700
  diagnostic, configures timers/DSP voice parameters and reacts to
  normal controller input. The current voice's aligned stereo pulse
  exactly matches independent Snes9x within the stated scope.
- The timed console retains CPU, peripheral and APU state alongside
  WRAM, VRAM, CGRAM, OAM and all 64 KiB ARAM in a unified page journal.
  A live DSP request holds virtual master time while shared memory
  responds. Confirmed PCM is staged and released once, independently
  of speculative simulation state.
- Latest autonomous RTL performs a pressed speculative branch, silent
  branch, rewind and pressed replay, comparing the complete CPU/device
  checkpoint and two complete physical-memory scans before releasing
  audio. A bad independently derived PCM signature must fail.
- Cartridge mapping is still a modeled subset; the fixtures here
  are original LoROMs and do not imply arbitrary game compatibility.
- The previous full original Mode 1 and HDMA diagnostic has independent
  complete 256×224 raster comparison. The latest autonomous board
  diagnostic is a telemetry screen plus original audio self-check, not
  a live commercial game display.
- Yosys structural mapping of the complete autonomous logic passes
  for the Cyclone V family. Native ALUT, FF, M10K, MLAB and multiplier
  primitive counts are not physical utilization, placed timing or
  complete framework fit.

## Official source-only board projects

[Study 099](../099-mister-65c816-diagnostic) is still the recommended
small first-board evaluation project. It exercises CPU rollback and
the official framework without enabling external memories, networking
or audio. The newer Study 122 source project adds the much larger
autonomous CPU/APU/PCM check, still exposing only a diagnostic
telemetry screen. Both use the same pinned official MiSTer template
revision d6324f239f43d3b357ddcd82326e10533e32af6e, target
5CSEBA6U23I7, clock FPGA_CLK2_50 / PIN_Y13, 50 MHz constraint and
the existing framework pin and I/O standards. No pin changes, new
clock exceptions or PLL changes are introduced.

Obtain the pinned template separately from its official repository.
Run the source preparation command from this study:
`python3 build.py /path/to/official-template /new/prepared/project`.
The preparation verifies all 78 pinned SHA-256 entries, generates the
original voice.hex program from source and writes a complete input
manifest. It does not run a vendor build by default. The optional
board regression in board-test.sh verifies exact prepared QIP inputs
and the pinned actual HPS wrapper without connecting to a physical board.

## Board gates that remain blocked

1. Obtain **official Quartus Prime Lite/Standard 17.0.2 Build 602**
   and official Cyclone V support through the vendor. The original
   download path still blocks this lab; do not use an unverified
   proprietary redistribution. The open Yosys/Mistral structural
   results do not substitute for the complete vendor framework fit.
2. Compile the smaller 099 official project first using its
   version-checked build.py. Separately compile the source-only 122
   candidate after that. Confirm actual device fit, timing corners,
   setup/hold/recovery/removal, declared and unconstrained clocks,
   PLL/HPS interfaces, reset/CDC and fitted I/O/voltage/pin standards.
   A logical PASS and estimated native block counts do not establish
   any of these physical properties.
3. Only after reviewing the actual official reports, separately
   authorize a physical validation on one MiSTer. Use a known
   rollback/recovery path and the small 099 self-test first.
   Check diagnostic PASS, stable raster and menu reset/repeat.
4. The larger 122 candidate can be tested after its own independent
   fit/timing review. Its framework adapter deliberately drives
   physical audio low, leaves unused external memory and SD buses
   quiet, and does not run an HPS host service. It is not a production
   SNES core or a netplay client.

No programming file or physical board action is part of the study.
Do not treat this source handoff as an authorization to program.

## Production-console compatibility gates

These are explicit engineering tasks, not local setup steps or
a reason to misrepresent a demonstration as a complete SNES:

- Complete CPU instruction/exception semantics where still restricted,
  physical 5A22 internal/dummy/bus cycles, interrupt timing, refresh,
  cartridge RAM/mapper behavior, open bus and enhancement chips.
- A real-time PPU raster owner with correct arbitration, overscan,
  Mode 0–7 coverage, the remaining tile/OBSEL modes, sprite overflow
  flags/priority/rotation, windows, color math and midline effects.
  Current original fixtures cover an independently matched Mode 1
  profile and full-frame HDMA scroll, not all modes or physical cycles.
- Complete SPC700 instructions, timers/ports timing, live S-DSP
  eight-voice playback, arbitrary pitch, full Gaussian table,
  envelope/key-on/off behavior, modulation, noise, echo/FIR and
  physical APU clock crossing. The exact current diagnostic is
  one fixed-pitch direct-gain voice.
- Cartridge and network identity, secure matchmaking/transport
  integrated with the **latest** full-console state and confirmed
  audio/video. Earlier network experiments prove bounded
  architectures, not a complete production commercial-game core.
- Test user-supplied lawful ROM images only after the corresponding
  machine support is qualified; do not reconstruct or distribute
  proprietary games. N64 and Analogue Pocket are separate later targets.

The first physical diagnostic doesn't require another MiSTer, nor a
complete commercial game core. At this point the external blocker for
the first board evaluation is the official vendor fitting and timing
gate, followed by explicit authorization to test the physical device.
