# 041 · Shared-clock scanout

A double-buffered 160×120 indexed framebuffer presents confirmed frames
at 640×480 using integer 4× scaling. Both source and scanout run in one
50 MHz domain; a clock enable produces nominal 25 MHz pixels. No generated
or gated clock, asynchronous bank handoff, or duplicated framebuffer is
required in this architecture.

The original gated read version mapped poorly in the open flow. The
registered read port isolates RAM access from display control and permits
block-RAM mapping without changing the observed raster.

```sh
bash test.sh
CAPTURE_PATH=/tmp/scaled-pixels.txt bash test.sh
python3 tests/capture_svg.py /tmp/scaled-pixels.txt /tmp/scaled-frame.svg
bash synth-baseline.sh /tmp/scanout-baseline
bash route.sh /tmp/scanout-route
```

The H/V timing uses a nominal 25 MHz pixel enable, 800×525 total pixels,
and negative sync. A real VESA-compatible wire timing, transmitter, clock
generation and electrical verification remain separate.

See [RESULTS.md](RESULTS.md). No physical display pins are driven or board
programmed in this offline experiment.
