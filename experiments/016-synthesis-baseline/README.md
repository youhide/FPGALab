# Experiment 016 · Synthesis Baseline

**Question:** Can the integrated rollback console move beyond a simulation-only memory model to a synthesizable top, and how does framebuffer clocking affect its Cyclone V resource mapping?

![Portable synthesis top](architecture.svg)

This experiment assembles the original CPU, page undo, rollback coordinator, renderer, and audio confirmation path as a synthesizable module. Its word RAM has synchronous read/write ports, backpressure, bounded address checking, and a deterministic 4,096-clock initialization of the live bank. History is initialized logically by the rollback controller's validity metadata, not by resetting the full RAM array.

The top has two configurations:

- **Dual clock:** retain the independent source/display clocks from experiment 011.
- **Shared clock:** drive both pipeline and display logic from the same clock, keeping the existing bank ownership and frame-boundary swap. This is an alternative synthesis configuration, not a claim that the board has independent clocks or a finished video interface.

## Run on Linux

```sh
cd experiments/016-synthesis-baseline
bash test.sh
# Optional: Yosys 0.52 with ABC and synth_intel_alm support
bash synth.sh /tmp/fpgalab-synthesis all
```

The simulation test checks the synchronous RAM, live-bank boot without testbench initialization, and the full integrated rollback and output oracle in both clock configurations. The optional synthesis script maps both into Cyclone V-family primitives, runs `check -assert`, and exports machine-readable counts and full local logs. Select `dual` or `shared` instead of `all` to run only one configuration. No netlist, credential, or machine configuration is required in the repository.

[Study results](RESULTS.md) contain the captured output and resource comparisons. This is family-level technology mapping only. It does not create a MiSTer bitstream, perform placement, routing, timing closure, clock/reset constraints or hardware testing.
