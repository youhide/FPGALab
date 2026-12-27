# 079 · 65C816 stack and arithmetic offline fit

![Integrated probe and offline routing evidence](evidence.svg)

The previously tested nested-call console now uses the expanded CPU
from 078, with an original program that performs binary subtraction,
comparison, a taken conditional branch and a full RAM readback in each
frame. A deliberately unsupported opcode behind the branch detects an
incorrect control-flow result. All stack and ordinary RAM writes pass
through the existing bounded page journal.

The autonomous probe issues four forward frames, a refused fifth frame,
four late corrections, and a final readback. It requires the full
published CPU checkpoint to match a separately calculated decrementing
sum; the last read of live RAM places that sum in A after both
subroutines unwind. An intentionally wrong oracle must fail.

```sh
bash test.sh
# Optional experimental open toolchain, local output directory only:
bash route.sh /tmp/fpgalab-stack-arithmetic-fit
```

This is an isolated diagnostic mapping against the Cyclone V device used
by the DE10-Nano. It is not the complete MiSTer framework, and its RBF
is not electrically qualified or authorized for physical loading.

[Study results](RESULTS.md)
