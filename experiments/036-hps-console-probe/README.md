# 036 · Integrated HPS console probe

This offline board-facing top connects the hard Cyclone V HPS GP primitive,
the 035 segmented transport, and the real pooled mailbox console with the
030 multi-stage CPU. The autonomous test sequencer is no longer the source
of console commands. A diagnostic LED observation mux retains raster and
audio output signals.

The HPS primitive is modeled as a behavioral port in simulation and as a
black-box vendor primitive declaration during synthesis. The simulated host
drives the port, boots the console, writes real mailbox commands, compares
the resulting register snapshot and confirms the rendered frame.

```sh
bash test.sh
bash route.sh /tmp/hps-console-probe
```

The route uses the 034 best-performing settings (seed 3, timing-driven
rip-up) with the 50 MHz constraint. It is not the MiSTer framework, a
physical video/audio pipeline, or an ARM hardware driver.

See [RESULTS.md](RESULTS.md). No actual HPS or FPGA hardware programmed.
