# 083 · 65C816 interrupt rollback offline fit

![Autonomous interrupt rollback diagnostic evidence](evidence.svg)

The event-aware journaled console from 082 now has an autonomous
diagnostic driver with an independent arithmetic oracle for the full
system checkpoint. It predicts absent remote events, deliberately
fills the four-frame window, then corrects each slot to exercise all
four combinations of IRQ/NMI, including pending events carried into
the next group. A final live RAM readback consumes the remaining IRQ.

The diagnostic compares the complete published checkpoint after every
command, verifies full-window rejection and latches its pass/fail
result. A deliberately incorrect oracle must fail.

```sh
bash test.sh
# Optional isolated open-backend place and route:
bash route.sh /tmp/fpgalab-interrupt-fit
```

This is an offline diagnostic targeting the Cyclone V used by MiSTer.
No full board framework, pin-level interrupt timing or physical
qualification is implied. Do not load the candidate on hardware.

[Study results](RESULTS.md)
