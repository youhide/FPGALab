# Study 021 · Shared Page Pool

Incremental copy traffic and allocated footprint are different problems. The fixed-bank page-undo design avoids copying unchanged pages but reserves a full memory bank for every retained frame. The shared pool now stores only allocated before-image pages, with a finite capacity and an explicit exhaustion result.

![Shared before-image pool architecture](architecture.svg)

## Reserved memory geometry

| Logical memory | Fixed four-bank undo | Shared 32-page pool |
|---|---:|---:|
| Live RAM | 16 KiB | 16 KiB |
| Reserved history | 64 KiB | 4 KiB |
| Total word RAM | 80 KiB | 20 KiB |
| Maximum stored 128-byte page before-images | 512 | 32 |
| Logical frame window | 4 | 4 |

For these configurations, reserved history falls by **93.75%** and total reserved word RAM by **75%**. This is a capacity tradeoff, not compression of an arbitrary dense workload: the shared pool can hold at most 32 page before-images across all retained frames. The fixed configuration can retain 128 page before-images for each of four frames. The pool refuses an unseen page when full instead of overwriting history.

## Exact verification

| Metric | Observed |
|---|---:|
| Commands (main randomized and directed test) | 1,104 |
| Rejections | 6 |
| Capacity refusals | 2 |
| Exact live RAM word comparisons | 876,544 |
| Maximum simultaneously allocated history pages | 32 |
| Accepted history writes in test | 21,921 |
| Maximum command duration | 10,250 simulated clock edges |
| Additional exact guest-port reads in synchronous top | 4,096 |

The test explicitly filled all 32 slots, verified that a rejected new-page write did not mutate live memory, and successfully wrote an already logged page while the pool was full. Aborting restored the current frame and freed only its entries. Selective confirmed-floor release preserved the remaining frames, and an empty-frame sequence still obeyed the four-frame history bound. Twenty-four mixed groups repeatedly advanced, rewound, replayed, verified full memory and retired the history. Separate tests confirmed wraparound across frame 0xffffffff, a failed history copy quarantining before live mutation, and a failed rewind not publishing an earlier frame. The synthesizable RAM/arbiter test restored all 4,096 live words through actual guest-port reads.

## Cyclone V synthesis comparison

Both controller/RAM tops are synthesized with a read-only guest port and word arbiter, preventing the live RAM from being optimized away as unobservable. Yosys 0.52 maps them as separate standalone blocks, without place or route.

| Mapped primitive | Fixed-bank top | Shared-pool top |
|---|---:|---:|
| ALUT2–6 | 911 | 812 |
| Arithmetic ALUT | 250 | 432 |
| FF | 265 | 382 |
| M10K | 80 | 21 |
| MLAB | 320 | 7 |

![Comparison of reserved memory and mapped block-RAM primitives](resources.svg)

The main word RAM maps to 80 M10K cells versus 20; the pool's frame-tag metadata maps to one additional M10K. Total mapped M10K primitives decrease by 73.75%. These are mapped primitive counts, not fitted device utilization or physical read/write timing. A scan of up to 32 entries replaces the fixed-bank dirty-bit lookup; the allocation and replay cost now depends on pool occupancy and memory latency. The counted logic is for two different controllers and does not prove one is faster.

Raw [fixed-bank](fixed-stat.json) and [shared-pool](pool-stat.json) synthesis statistics are included. Both completed structural checks with zero reported problems.

## Integration boundary

The pool does not silently drop history or mutate an unlogged page. A guest coordinator must inhibit guest reads during rewind, restore its registers when aborting an open frame, release only confirmed history, and distinguish a recoverable normal-frame capacity refusal from a failure during a multi-frame replay. The existing integrated CPU rollback and Rust netplay sessions continue using the proven fixed-bank implementation. The next experiment must integrate admission and rollback failure policy before claiming the smaller footprint for the full console.
