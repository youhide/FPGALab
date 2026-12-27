# 087 · 65C816 mutable-pointer offline fit

![Autonomous pointer-target verification and timing](evidence.svg)

The mutable-pointer console from 086 is wrapped in an autonomous
diagnostic. Each four-frame group predicts remote input zero, refuses
a fifth outstanding frame and corrects four slots. An independent
oracle updates two target counters mathematically, removing a local
contribution from the predicted target when a correction selects a
different address. Two final frames read back both targets through the
real pointer program, with the second contributing a known value.

The full architectural checkpoint and pending events must agree
after each accepted operation; the verdict is sticky. A deliberately
wrong reference must fail.

```sh
bash test.sh
# Optional isolated open-backend route:
bash route.sh /tmp/fpgalab-pointer-fit
```

This is an offline diagnostic for the device used by the DE10-Nano,
not the complete MiSTer framework or an electrically qualified image.
Do not program the candidate on a board.

[Study results](RESULTS.md)
