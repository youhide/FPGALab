# 028 · Open Raster Probe

An offline Cyclone V routing experiment that connects the existing autonomous
rollback self-test (023) to the diagnostic raster generator (024), then exposes
a selectable byte of the raster or status through ordinary LED signals.

The direct connection is compared with a one-clock registered telemetry
boundary. The latter isolates video decoding from the diagnostic result
registers without changing the rollback engine or the raster clock.
The switches and LEDs are observation signals, **not a VGA or HDMI interface**.

![Experimental probe and routing results](evidence.svg)

## Reproduce

From this directory:

```sh
bash test.sh
```

This uses the same Icarus Verilog requirements as the previous experiments.
For optional offline synthesis and place-and-route, use the pinned tools and
build instructions in [027](../027-open-cyclonev/README.md):

```sh
bash route.sh /tmp/fpgalab-raster-route
```

The output directory must be new and outside the repository. The script
records all three baseline seeds and the registered seed, including failures.
An output candidate is rejected if the router exits unsuccessfully or any
reported timing check fails, even if a file was generated.

See [RESULTS.md](RESULTS.md) for measured data and qualification limits.
No physical board was programmed. The RBF files are not distributed.
