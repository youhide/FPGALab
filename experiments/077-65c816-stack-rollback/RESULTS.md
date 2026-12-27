# 077 · 65C816 nested call stack rollback — results

![Nested call stack and page replay validation](evidence.svg)

## Real stack memory through the existing history engine

The 076 CPU, 075 registered command admission and pre-existing
hybrid rollback coordinator/page pool are combined with a small
original banked program. The per-frame instruction sequence performs
a nested native JSR/JSL, saves A/X, computes an input-dependent
accumulator value, pushes and pulls it, stores the result in live
RAM, unwinds both calls and increments X.

A fixed four-frame history uses two 128-byte before-image pages
per frame: page-one stack and the counter data. The write gate permits
only the known stack page and the actual two-byte counter address;
the page pool permits eight pages and each frame has a thirteen-write
limit. All memory modifications, including return addresses, pass
through the same journal.

| Check | Observed |
|---|---:|
| Frames executed forward per peer | 128 |
| Late input corrections | 128 |
| Historical frames replayed | 320 |
| Groups with genuinely differing speculative stack **and** RAM | 32 |
| Golden peer journal writes | 1,664 |
| Predicted/replayed peer journal writes | 5,824 |
| Full 4,096-word RAM comparisons | 131,072 |
| Exact published CPU state comparisons | 32 groups |
| Total frame/repair publications | 384 |
| Peak history pages per console | 8 |
| Full-window, stale and invalid-floor requests refused | 66 |
| Confirmed state or RAM divergence | 0 |

The test checks both complete live RAM images, the independently
accumulated input sum, the CPU's fully restored stack pointer and
the exact three words containing the nested return addresses, saved
index and input-dependent pushed sum. Before repair both the data
word and input-dependent stack word actually differ; after replay
the entire RAM image and architectural state agree. The remaining
live words retain their seeded values.

## Failure containment

Injected read failure and an acknowledged-but-rejected partial
stack write freeze the last published checkpoint. The latter occurs
after the low byte of the temporary input-dependent stack value is
written, but before its ordinary data store. The actual modified
stack byte remains quarantined in the terminal faulted guest; it is
never advertised as committed state. Reset reinitializes both
consoles and their stack/data words. No physical device was involved.

## Offline technology mapping

The complete fixture maps through Yosys Cyclone V structural checks
to 3,542 ALUT cells, 1,752 flip-flops, 17 M10K and 203 MLAB cells.
The configured and observed peak before-image payload is 1 KiB
(eight 128-byte pages), compared with 64 KiB of full RAM snapshots
for four frames. The payload comparison excludes register/tag/
controller storage and is specific to this bounded two-page program.

This validates the architecture with nested subroutine stack writes,
not general SNES software, multi-writer DMA, peripheral timing,
interrupt handling, electrical support or physical fitting.
No hardware artifact was generated or installed by this study.
