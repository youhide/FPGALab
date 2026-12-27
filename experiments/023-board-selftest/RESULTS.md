# Study 023 · Board Self-Test

The first-board rollback gate can now execute without a host: a synthesizable sequencer issues a fixed Rust-generated trace to the original Rally core and generic rollback controller, checks every completed canonical state, verifies the actual checkpoint restore bus, and latches success or diagnostic failure.

![Autonomous FPGA test path](architecture.svg)

## Observed self-test result

| Metric | Observed |
|---|---:|
| Autonomous command completions | 196 |
| Forward logical frames | 160 |
| Successful corrections / exact 16-byte restore checks | 24 |
| Expected rejected commands | 12 |
| Maximum requested replay depth | 32 |
| Positive trace simulated clock edges | 1,514 |
| Intentional oracle mismatch | failed at command 7 |
| Intentional missing response | watchdog failed at command 9 |
| Reset and repeat | passed |

Final canonical state: `000000000000010314102606000000a0`.

The 256-row test ROM is generated independently by the Rust Rally timeline. Each nonterminal row packs the controller command, expected rejection, and all 128 expected canonical state bits. The terminal row preserves the last expected state; remaining rows are padded. The regenerated ROM matched [vectors.mem](vectors.mem) byte for byte. The measured [acceptance record](expected.json) includes the exact SHA-256.

![Measured self-test checks and negative controls](evidence.svg)

The test creates no physical graphics or board output. The figure visualizes observed Linux verification, not a photograph of a running device.

## Technology mapping

Yosys 0.52 mapped the autonomous Rally self-test, including its checkpoint engine, ROM and diagnostics into Cyclone V-family primitives. The structural check reported zero problems.

| Mapped primitive | Count |
|---|---:|
| ALUT2–6 | 1,236 |
| Arithmetic ALUT | 395 |
| FF | 946 |
| M10K | 2 |
| MLAB | 132 |

The [raw mapping statistics](synthesis-stat.json) can be reproduced via the synthesis script. The positive configuration was mapped without fault-injection parameters enabled. No physical board fitting, clock timing, ROM initialization in a specific bitstream, or on-device execution was tested.

## Next gate

The [first-board plan](FIRST_BOARD.md) lists the actual minimal core sources, template/tool references and acceptance record. A board-specific wrapper and Quartus build are still required. The user need not acquire a second device merely to verify this autonomous rollback exercise.
