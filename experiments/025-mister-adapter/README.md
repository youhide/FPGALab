# Experiment 025 · MiSTer Evaluation Adapter

**Question:** Can the autonomous rollback test and verified video display be connected to the official MiSTer core-facing interface without forking the template or copying its framework into this laboratory?

![Pinned framework and original lab adapter](architecture.svg)

The original `emu` adapter uses the external template's public port header and `hps_io` interface, routes its 50 MHz clock to the board-neutral diagnostic display, maps negative sync pulses to the framework example's positive polarity, and leaves unused memory and peripheral interfaces inactive. A menu reset restarts the self-test rather than resetting the raster timing. The status display and pass LED are the first-board gate; there is no hardware networking or commercial console in this evaluation core.

## Prepare a local build project

The manifest pins official [Template_MiSTer revision d6324f2](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e). Download the upstream archive, extract it separately, and run from this study directory:

```sh
curl -fL https://codeload.github.com/MiSTer-devel/Template_MiSTer/tar.gz/d6324f239f43d3b357ddcd82326e10533e32af6e -o /tmp/mister-template.tar.gz
tar -xzf /tmp/mister-template.tar.gz -C /tmp
python3 prepare.py /tmp/Template_MiSTer-d6324f239f43d3b357ddcd82326e10533e32af6e /tmp/fpgalab-mister-evaluation
```

The output directory must not exist and must be outside both the upstream template and the public lab checkout. Every one of the 78 upstream files is SHA-256 verified before copying; only manifest-listed files are copied, and the six original lab sources are installed in the separate output directory. The official source and its notices remain external. The source project is never modified, and the script does not compile or program hardware.

Then, in a suitable Linux environment with Quartus Prime 17.0.2 (as recommended by the [official template](https://github.com/MiSTer-devel/Template_MiSTer)), first verify the unmodified template compiles, open the prepared `Template.qpf` and run the normal compile/fit/timing flow. Confirm constraints, actual device, ROM initialization, clock/reset behavior, and the [first-board acceptance record](../023-board-selftest/FIRST_BOARD.md). Review all combined framework licensing obligations before distributing anything. No combined source or RBF is committed to FPGALab.

## Run the adapter simulation

```sh
bash test.sh
# Optional: validate against the pinned official header instead of the local interface fixture:
MISTER_TEMPLATE_DIR=/tmp/Template_MiSTer-d6324f239f43d3b357ddcd82326e10533e32af6e bash test.sh
```

Both tests use a deliberately limited HPS stub to stimulate menu reset and instantiate the adapter's real self-test and video RTL. The optional test validates the complete pinned manifest, checks named HPS ports, prepares a local project copy and compiles against the actual upstream `emu_ports.vh` in default and optional-port configurations. See [RESULTS.md](RESULTS.md) for the measured results. None of these simulations runs the full MiSTer firmware or Quartus.
