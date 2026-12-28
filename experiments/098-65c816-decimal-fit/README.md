# 098 · 65C816 decimal lookahead and autonomous routing

![Decimal carry lookahead and route comparison](evidence.svg)

Integrate the expanded 65C816 CPU and composite checkpoint
into the autonomous rollback diagnostic using the same bounded
memory history and host admission as Study 090. Every frame
and replay computes the direct-page address 2000 by executing
LDA #1999, SED, CLC, ADC #0001, CLD, TCD. Incorrect decimal
arithmetic therefore changes a real subsequent memory address
and cannot be dismissed as a decorative instruction.

The first integrated timing trial with the serial four-digit
correction chain failed the 50 MHz route gate. The updated CPU
uses independently computed raw digit sums, generate/propagate
terms and an explicit carry prefix. Correction is local to
each nibble, and overflow still samples the final unadjusted
digit. No extra cycle, altered checkpoint, false timing path
or reduced frequency target is introduced.

```sh
bash test.sh         # autonomous diagnostic + carry truth tables + full CPU regression
bash test-corpus.sh  # optional pinned independent decimal fixtures
bash route.sh /tmp/decimal-lookahead
# Reproduce the rejected unchanged serial baseline (nonzero exit expected):
bash route.sh /tmp/decimal-serial baseline
```

The target remains 5CSEBA6U23I7, 50 MHz, with the pinned
source-built Open Cyclone V flow from Study 027. The board-facing
diagnostic is an *isolated* proof, not the official MiSTer framework.
The accepted candidate was reproduced byte-for-byte on a second full build.
Outputs must remain outside this repository; rejected outputs
are discarded. No hardware is programmed.

[Measured results and qualification boundary](RESULTS.md).
