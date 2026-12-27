# 074 · 65C816 pooled memory replay — results

![Pooled replay results and state agreement](evidence.svg)

## Architecture reuse

The original instruction-stepped CPU from 073 is wrapped with a
six-instruction frame adapter. The wrapper packs its 128-bit
architectural state plus a 32-bit frame tag into the existing hybrid
coordinator checkpoint. The components from 009, 010, 016, 021 and 022
are used unchanged. An intercepted byte store reads its live 32-bit
word, changes only the addressed byte, and waits for the page journal's
acknowledged write before retiring the CPU bus request.

This fixture executes a native-width accumulator loop on 16 KiB RAM:
load, clear carry, add the input, store, increment index, branch. The
first peer receives correct inputs immediately; the other predicts the
remote input and then receives corrections. Groups of four
frames are confirmed and history reclaimed before the next group.

| Check | Observed |
|---|---:|
| Forward frames per peer | 128 |
| Late input corrections | 128 |
| Historical frames replayed | 320 |
| Exact full live RAM word comparisons | 131,072 |
| Public frame/repair publications | 384 |
| Peak live history pages per console | 4 |
| Full-window, stale and invalid-floor commands refused | 66 |
| State or RAM divergence at confirmed checkpoints | 0 |

The fixture compares both architectural checkpoints, all 4,096 live
RAM words and the independently accumulated input sum. It also checks
that the upper half of the stored word and every unrelated RAM word
remain unchanged. No intermediate CPU checkpoint is published
during correction.

## Failure containment

An injected load-response failure and a response rejection after the
first byte store both preserve the last published register state.
The latter intentionally leaves partially changed live RAM
quarantined: the faulted console refuses further requests, rather
than presenting that RAM as confirmed state. A full reset
reinitializes both peers and their live memory. These are
simulation-only faults injected at the acknowledged interfaces.

## Offline mapping

Yosys Cyclone V technology mapping reached 3,206 ALUT cells, 1,496
flip-flops and 17 M10K blocks, with 203 MLAB cells. The configured
eight-page history pool is 1 KiB; the observed workload used 512 bytes.
A fixed four-frame snapshot of 16 KiB RAM would provision 64 KiB
of history, versus this bounded 1 KiB pool. This is a capacity
comparison, not a claim that arbitrary games can never exceed the
pool. See [synthesis.json](synthesis.json).

## Scope

The program is deliberately small, the input interface is synthetic
and the CPU is still the partial instruction-level implementation
from 073. Arbitrary software, multi-writer DMA, mapped peripheral
state, interrupts and console timing are not modeled. The host
confirmation floor is not a network authentication layer.
No place-and-route, physical timing or console compatibility claim is
made by this mapping. No hardware was accessed.
