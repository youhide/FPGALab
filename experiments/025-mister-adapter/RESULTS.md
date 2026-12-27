# Study 025 · MiSTer Evaluation Adapter

The first-board evaluation project can now be prepared reproducibly from a pinned official template without editing it in place or publishing its framework implementation in this repository. The original adapter exposes the verified self-test display through the core-facing interface.

![MiSTer evaluation project preparation](architecture.svg)

## Verified against the pinned interface

| Check | Linux result |
|---|---:|
| SHA-256-verified upstream template files | 78 |
| Original lab source/ROM files copied into the separate evaluation project | 6 |
| Named HPS signals checked against upstream declarations | 40 |
| Existing output directory refused | Passed |
| Modified template refused before output creation | Passed |
| Interface checks, default official port configuration | 7,800 |
| Interface checks, optional framebuffer/palette/secondary-SDRAM configuration | 7,800 |
| Autonomous test executions | 2 per configuration |

The actual pinned `emu_ports.vh` was used for these interface simulations, with a local HPS stub instead of the hardware framework implementation. Both configurations showed the exact 196 command, 24 restore, and 12 rejection counts, including after a simulated menu reset. The reset restarted the diagnostic while raster timing continued. Video signals, pass LED, muted audio and inactive memory/peripheral outputs were checked. A separate default fixture allows the ordinary Linux regression to run without downloading framework files.

The adapter connects a framework HPS module for the menu/status interface, but does not implement the underlying HPS protocol or use SD block transfers. Two disabled virtual channels are declared to keep the unused array interfaces explicit and compatible with the Linux simulator. The positive sync convention follows the pinned template example; actual scaler/display acceptance remains unverified.

The exact local preparation and interface test output is available in [measured-run.txt](measured-run.txt). The [template manifest](template-manifest.json) pins upstream revision and file hashes, and the generated local build manifest independently hashes the six original evaluation files.

## Expected diagnostic display

![Verified passing diagnostic raster from study 024](../024-board-status-video/pass.png)

This is the previous study's actual RTL capture of the same diagnostic display module, not a capture from MiSTer. The adapter checks the same self-test counters and state through its own interface simulation.

## Remaining platform gate

The prepared project is **not a compiled bitstream**. The official template targets Cyclone V 5CSEBA6U23I7 and recommends Quartus 17.0.2 ([template](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e), [device assignments](https://github.com/MiSTer-devel/Template_MiSTer/blob/d6324f239f43d3b357ddcd82326e10533e32af6e/sys/sys.tcl)). Quartus is not installed in the current Linux test environment. The vendor's [17.0 Linux download page](https://www.altera.com/downloads/fpga-development-tools/quartus-prime-lite-edition-design-software-version-17-0-linux) lists a 14 GB minimum disk requirement for Lite; a suitable installation environment is required. Full framework elaboration, placement/routing, timing and the physical HPS interface still need validation.

Only a successful board-specific compile and fit should produce an evaluation RBF. The first on-board test requires the readout specified in study 023. The hardware has not been accessed, flashed, or programmed, and the separate original FPGALab source remains unchanged by external framework copying.
