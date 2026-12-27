# 091 · 65C816 memory ALU and RMW offline fit

![Autonomous RMW readback and timing](evidence.svg)

The updated console from 090 adds a real LDY direct-page readback after
the frame's INC direct-page read-modify-write. The autonomous driver
from 087 checks this new Y value in the published CPU checkpoint,
together with the selected indirect target, CPU registers and pending
interrupts. The counter's increment is therefore observable in the
autonomous verdict, not merely through the simulation's RAM access.

```sh
bash test.sh
# Optional isolated Cyclone V open-backend route:
bash route.sh /tmp/fpgalab-rmw-fit
```

An intentionally incorrect oracle must fail. The open-flow candidate
is only an isolated diagnostic and is not approved for physical loading.

[Study results](RESULTS.md)
