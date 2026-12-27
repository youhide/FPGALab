# 075 · 65C816 pooled replay offline fit — results

![Autonomous rollback probe and timing evidence](evidence.svg)

## Autonomous circuit

The diagnostic drives the actual 074-derived CPU/RAM pipeline with
eight groups of four speculative frames. Each group rejects an
attempt at a fifth frame, then repairs the four predicted remote
inputs. A final zero-input frame rereads the result from live RAM.
The full architectural state and frame tag are checked by the
diagnostic; a deliberately wrong oracle causes a sticky FAIL.

| RTL validation | Result |
|---|---:|
| Autonomous commands | 73 |
| Final frame | 33 |
| Final RAM word | `bbcdc8f0` |
| Cycles per run | 53,066 |
| Independent reset runs | 2, identical |
| Bad oracle | Rejected |
| Entire 24-bit address space decode comparison | 16,777,216 exact |
| Bounded confirmation predicates | Exact, including counter rollover |
| Captured command/floor external mutations | Rejected or ignored as appropriate |
| Full 074 replay/fault regression | 128 corrections, 320 historical replays, 131,072 exact RAM words |

The registered program-response stage adds a deliberate clock of
latency per fetch. The host admission stage captures frame differences
and command fields on acceptance, checks bounded ranges on the next
clock and dispatches only the immutable command. The existing page
undo, register rollback, memory arbiter and synchronous RAM modules
remain unchanged.

## Offline Cyclone V fit

Pinned target: `5CSEBA6U23I7`; fixed seed 1 and 50 MHz.
The original range-decoder path was followed by three incremental
attempts. A run is accepted only if **every** reported timing sample
meets the target, the tool returns success and the final report agrees.

| Candidate | Final modeled MHz | Result |
|---|---:|---|
| Direct range decoder, combinational ROM | 48.40 | Rejected |
| Equivalent prefix decoder | 46.08 | Rejected |
| Prefix + registered ROM response | 47.42 | Rejected |
| Registered command admission + ROM response | 52.16 | Accepted |

The second and third attempts exposed different limiting paths.
The final candidate separates confirmation-frame subtraction from
range comparison and controller dispatch, rather than relying on
a different random placement seed. Its three modeled frequency
checks are 78.72, 52.76 and 52.16 MHz. It uses 3,537 modeled
combinational cells, 1,740 flip-flops, 17 M10K blocks and four
I/O pins. The final modeled margin over 50 MHz is 4.32%.

A second independent invocation of the same route script produced byte-identical measurement JSON and RBF. See [repeated measurement](repeat.json).

Accepted local RBF SHA-256:
`c7fe3dffddd1307322046244174c4fd227335ad9949649544833f08f243ca441`.

The rejected artifacts are removed by the same strict rule used
in earlier diagnostics. See [final measurement](measurements.json),
[original rejected range decode](rejected-range-decode.json),
[rejected prefix decode](rejected-prefix-decode.json) and
[rejected registered ROM](rejected-registered-rom.json).

## Qualification boundary

These are modeled open-tool results for an isolated diagnostic,
not measured physical timing. The current open backend still
does not implement the complete official MiSTer wrapper, full
HPS/PLL and electrical configuration. The partial 65C816 ISA is
not a complete SNES CPU, and the program/input fixture is original
and synthetic. No hardware binary is committed, no device was
accessed and nothing was programmed.
