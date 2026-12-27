# First physical board gate (planned)

The first hardware objective is deliberately narrow: run the self-test from this study on one MiSTer-compatible FPGA and observe the same exact completion record as Linux simulation. It does not require a second MiSTer, a network connection, commercial ROMs, or the integrated experimental CPU.

## Platform preparation

The official [MiSTer developer template](https://github.com/MiSTer-devel/Template_MiSTer) recommends Quartus 17.0.2. Its [device assignments](https://github.com/MiSTer-devel/Template_MiSTer/blob/master/sys/sys.tcl) target Cyclone V 5CSEBA6U23I7. The framework owns the hardware-facing top and expects a core-facing `emu` module; see the official [emu overview](https://mister-devel.github.io/MkDocs_MiSTer/developer/emu/) and [compilation instructions](https://mister-devel.github.io/MkDocs_MiSTer/developer/mistercompile/).

1. In a separate local build workspace, obtain and record the exact official framework revision. Verify its licensing and dependencies before distributing any combined project. Compile the unmodified template first to prove that the tool and target device are correctly configured.
2. Add only these original sources to an isolated evaluation project: `rtl/board_selftest.sv`, `../001-frame-sync/rtl/rally.sv`, `../003-rollback-engine/rtl/rollback_engine.sv` and the generated `vectors.mem`. The ROM file must be included with the proper path for synthesis and its SHA-256 verified against [expected.json](expected.json).
3. Use the [original evaluation adapter and project preparation script](../025-mister-adapter/README.md), which combine the autonomous test and diagnostic raster with the pinned official template in a separate local directory. The current adapter has passed Linux interface simulations against the pinned port header using an HPS stub. Do not guess pin locations or override existing platform assignments; actual clock/reset constraints must be verified in Quartus.
4. Compile the adapter and test logic in Quartus for the actual board. Inspect synthesis, fit, timing, ROM initialization, clock/reset constraints and reports. Only a successful flow may produce an evaluation bitstream. The Linux Yosys run in this laboratory is a resource-mapping check, not that build.
5. After the board owner authorizes testing, launch the isolated test core without updating firmware or modifying existing cores. Expose `finished`, `passed`, `failed`, the counters and diagnostic words through a read-only status path (or a framework-compatible display with an inspectable result). A single status LED alone is not enough evidence of the exact state.

## Acceptance record

| Field | Required |
|---|---|
| Command completions | 196 |
| Exact 128-bit checkpoint restores | 24 |
| Expected command rejections | 12 |
| Final frame | 160 |
| Final checkpoint | `000000000000010314102606000000a0` |
| Verdict | finished=1, passed=1, failed=0 |
| Reset/re-run | same result on a second execution |

The watchdog failure reason is code 3; mismatch reasons are 1 (command/result), 2 (checkpoint restore), 4 (ROM/end/count), and 5 (initial state). Record actual failure index and expected/observed words rather than claiming a passing board test after a timeout.

The intentional mismatch and missing-response tests belong to Linux simulation. The default board configuration must leave `CORRUPT_INDEX=-1` and `STALL_INDEX=-1`.

## After the gate passes

Only then move to a real, constrained ARM–FPGA transport for the word-addressed mailbox, initially with one physical core and a software reference on Linux. The portable Rust driver and netplay protocol already have simulator targets; the first transport adapter must implement reset epochs, ordering, bounded reads/writes and compatible session identity. A full console and Internet multiplayer test remain later milestones.

**Current status:** self-test ROM, HDL, positive/negative simulations, family-level technology mapping, diagnostic video and the original [evaluation adapter](../025-mister-adapter/README.md) are ready in this repository. The adapter and pinned local project preparation passed interface simulation; Quartus/full framework compile, fitting, timing, and actual board validation have not been run. No MiSTer has been accessed or programmed.
