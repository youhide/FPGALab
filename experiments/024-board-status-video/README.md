# Experiment 024 · Board Status Video

**Question:** Can the autonomous first-board self-test produce its own readable diagnostic screen entirely in synthesizable RTL, without a host or external framebuffer?

![Actual passing diagnostic screen](pass.png)

The original self-test from study 023 feeds a small bitmap-text renderer. It displays a pass/fail status, decimal command/restore/rejection counts, all 32 hexadecimal digits of each observed and expected 128-bit checkpoint, and the diagnostic reason and vector index. The design generates 640×480 active pixels within an 800×525 raster, including explicit blanking and negative sync pulses. A divide-by-two pixel enable gives a nominal 25 MHz from a nominal 50 MHz input clock. The actual signal/scaler timing on a physical board remains unverified.

## Run on Linux

```sh
cd experiments/024-board-status-video
bash test.sh
# Optional Cyclone V-family technology mapping:
bash synth.sh /tmp/fpgalab-status-synthesis
```

The test captures actual pixels from two independent RTL instances, one passing and one with a deliberately corrupted oracle. It compares an entire timed frame, blanking and sync counts, then decodes the diagnostic characters from the two captured rasters to verify the exact counters and checkpoint digits. Set `CAPTURE_DIR` to an existing directory to save the native PPM images.

See [RESULTS.md](RESULTS.md). This is a board-neutral logical video/status interface, not a physical HDMI implementation or a MiSTer-specific bitstream.
