# 076 · 65C816 stack and subroutine foundation — results

![Nested call stack and measured validation](evidence.svg)

## Instruction paths

The stack engine uses acknowledged byte requests in bank zero.
A native stack pointer wraps at 16 bits; ordinary emulation stack
operations wrap inside page one. Six additional internal phases
support high/low and bank push/pull. The published architectural
checkpoint remains 128 bits and restore is admitted only in IDLE.

| Opcode paths | Implemented behavior |
|---|---|
| PHA / PLA | M-width dependent, preserve upper accumulator byte when M=1 |
| PHX / PLX, PHY / PLY | X-width dependent, updated N/Z on pull |
| PHP / PLP | Always one byte; emulation M/X normalization after pull |
| JSR / RTS | Two-byte return address, same-bank continuation |
| JSL / RTL | Native mode, three-byte banked return; emulation mode traps |

JSL captures its original bank before fetching the bank operand,
then pushes the return address. RTS/RTL read the return bytes in
low/high order and advance to the following instruction. Internal
or dummy bus cycles are intentionally not modeled. No claim of
pin-level or cycle-accurate compatibility is made.

## Independent fixture

The extended Rust reference generates 22,000 instruction cases
across 44 selected encodings (42 implemented paths and two
unsupported cases), including native/emulation modes, stack page
and full-width wrap boundaries, arbitrary starting states and
different deterministic wait patterns in each replay.

| Check | Result |
|---|---:|
| Distinct vectors | 22,000 |
| Executions | 44,000 |
| Explicit traps per pass | 1,595 |
| Byte reads | 91,068 |
| Byte writes | 11,574 |
| Stalled restore attempts refused | 205,314 |
| Total observed bus cycles | 307,956 |
| State or byte-bus divergences | 0 |

The previous 073 generator also passes all 12,800 vectors twice,
together with its original real-memory program. During this review,
the earlier repeated wait-state schedule was corrected so the two
passes now actually differ per transaction; its measured stalled
cycle totals were updated. No architectural difference was found.

## Nested real-memory program

An authored test program saves A, X, Y and P, makes a long call into
bank one, clobbers registers, then returns to bank zero and restores
the original state. All twelve saved stack bytes are checked
in bank-zero RAM. The 17-instruction suffix replays under a
different wait schedule after the CPU checkpoint and touched stack
bytes are explicitly restored. The final registers and PC match
bit-for-bit. An additional emulation-mode PHA/PLA crosses the
page-one boundary and preserves the high accumulator byte.
The complete fixture commits 25 byte writes.

The 075 autonomous probe also passes both reset runs and the 074
pooled-memory regression passes 128 corrections, 320 historical
replays, 131,072 full-RAM comparisons and injected faults with
the new CPU substituted. This is a simulation compatibility check;
the old 075 fitting result does not apply to the enlarged CPU.
Automatic rollback of the new call/stack-writing program is the
next integration test.

## Offline mapping

| Module | ALUT cells | Flip-flops |
|---|---:|---:|
| 073 CPU | 768 | 207 |
| 076 stack/calls CPU | 1,077 | 253 |

Yosys Cyclone V technology mapping and structural check passed;
the statistics describe the isolated test module, not a placed
or physically timed core. See [synthesis.json](synthesis.json).
No complete SNES CPU, commercial-game compatibility, interrupts,
decimal arithmetic, full addressing modes or hardware support is
claimed.
