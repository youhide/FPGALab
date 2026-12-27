# 074 · 65C816 pooled memory replay

The instruction subset from 073 now executes a banked-address byte
program inside the existing hybrid rollback architecture. Its checkpoint
is paired with the existing bounded page history; no new history engine
or console emulator is imported.

![Pooled memory replay architecture](evidence.svg)

The fixture uses 16 KiB of live word RAM and 128-byte history pages.
The byte CPU issues a read/modify/write for each store; the merged
word is written only through the pooled history interface. The
coordinator replays corrected inputs with the same original CPU,
including register, status, program counter and memory restoration.

```sh
bash test.sh
# Optional Cyclone V technology mapping:
bash synth.sh
```

Each experimental frame executes six instructions. A deterministic
locally authored ROM fixture supplies the current input as an immediate
operand; this is a way to exercise corrected game inputs, not a SNES
controller/peripheral model. The host confirmation floor is a trusted
fixture input, constrained to retained history. The four-frame window
rejects excess speculation and stale/future corrections.

[Study results](RESULTS.md)
