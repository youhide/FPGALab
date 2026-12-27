# 042 · HPS console with shared-clock scanout

Integrate the 041 registered-read 4× scanout into the real 036 HPS mailbox
console. The 160×120 renderer writes the same two banks, while a 640×480
scanout reads them at nominal 25 MHz pixel enable in the shared 50 MHz
domain. This removes the previous independent display-clock handoff from
this integration variant. The public HPS GP input remains the same
behavioral interface, not a physical CDC claim.

```sh
bash test.sh
CAPTURE_PATH=/tmp/hps-frame-pixels.txt bash test.sh
python3 tests/capture_svg.py /tmp/hps-frame-pixels.txt /tmp/hps-frame.svg
bash route.sh /tmp/hps-scaled-console 3
```

The wrapper's ordinary LEDs are diagnostic observation only. H/V sync and
pixel enable are monitored, not driven to any physical video pins.
See [RESULTS.md](RESULTS.md).
