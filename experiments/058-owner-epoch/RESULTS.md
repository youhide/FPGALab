# 058 · Owner-observed reset epoch — results

![Owner generation reset verification](evidence.svg)

## Contract

A reset after a valid v2 trailer may have an uncertain command outcome.
The platform owner must invalidate the whole host transport epoch,
rather than let the guest guess whether its response belongs to an old
or new core. A guard around the serialized UIO owner checks its monotonically
advancing generation before acquisition, after acquisition, before and
after each word and following deselection.

Every successful acquisition is released exactly once. If the generation
changes during acquisition, the guard releases it before returning an
error; the outer serializer does not release twice. If it changes while
selected, the word receipt is rejected and the serializer still
deselects. If it changes during deselection, the transport is poisoned.
A stale guard never reacquires; a fresh instance is required.

## Verification

Three Rust unit cases passed. The first tests all six selected-operation
boundaries (begin, four words, end), confirming one acquire, one release
and no subsequent accesses. Another tests an already-stale guard before
acquisition, and the third confirms unchanged-epoch behavior.

| Host | Injected resets after v2 word | Old ports poisoned | Fresh sequence-zero steps | Exclusive sessions released |
|---|---:|---:|---:|---:|
| Native Linux | 4 | 4 | 4 | 640 |
| Cortex-A9 QEMU ARMv7 | 4 | 4 | 4 | 640 |

The simulator's single owner injects a genuine RTL core reset after
each of the four v2 write words in turn, with select still held. It
increments the owner generation when the explicit reset operation
returns. The guard rejects the interrupted request on return from that
word, including the trailer case where commit might have occurred before
reset. The transport does not retry or resume the command. The next
explicitly reconstructed session begins at sequence zero and executes
exactly one fresh STEP. The old port is checked for terminal rejection
without extra word accesses. All 1,280 sessions were released and the
testbench independently reports the same count.

The ARM test is machine code executed under QEMU 10.0.13; Icarus RTL
subprocesses remain native. The exact pinned v2 candidate source
manifest was checked before both actual hps_io simulations.

## Boundaries

This proof assumes the real platform owner observes every relevant
reset/reconfiguration event and advances its generation before returning
any potentially stale receipt. It cannot detect an asynchronous physical
reset unknown to that owner. It deliberately discards the old console
state; it does not provide state recovery or exact-once execution across
a reset. Main_MiSTer owner integration, clock-domain/electrical signoff,
full framework fitting and physical validation remain unqualified.
No board has been accessed.
