# 113 — CPU arithmetic MMIO

The original CPU now accesses the unsigned arithmetic
registers $4202–$4206 and $4214–$4217. An original,
synthesizable iterative shift/add and restoring-divide
unit avoids a combinational division operator. It
advances using the shared virtual master tick stream,
retains all working state, and publishes settled results
after eight or sixteen nominal six-master-tick intervals.

![Measured arithmetic cases and independent register readback](evidence.svg)

Multiplication reuses the retained multiplicand;
division reuses the retained 16-bit dividend.
A zero divisor produces quotient $FFFF and the original
dividend as remainder. The 112-bit arithmetic checkpoint
is included in the complete 851-bit device checkpoint,
so an interrupted operation can be restored at a
quiescent CPU boundary and completed deterministically.

Intermediate physical arithmetic result visibility and
overlapping operand writes are not modeled; busy
register operations fail closed. The 48/96 virtual
tick delay is an explicit bounded timing model based
on documented nominal operation lengths, not a
5A22 master-cycle-accurate claim.

```sh
bash test.sh
# Optional independent Snes9x 1.63 original-ROM check:
bash reference-test.sh /absolute/path/snes9x_libretro.so
```

The direct test covers every unsigned byte product,
32,768 dividend/divisor combinations covering all
possible divisors, early read refusal, exact delay and
mid-calculation checkpoint restoration. The integrated
test runs an original MMIO arithmetic program through
the actual CPU, timed system and memory journal,
rewinds and replays the complete result.

[Measured results](RESULTS.md).
