# Experiment 021 · Shared Page Pool

**Question:** Can incremental rollback reduce the actual reserved history footprint, not just copy traffic, while explicitly refusing work that exceeds a bounded pool?

![Fixed banks compared with a dynamic page pool](architecture.svg)

Study 008 copied only dirty pages, but still reserved four complete 16 KiB undo banks. This alternative retains the same 16 KiB live memory and four-frame logical history bound. It allocates before-images on demand from a shared 32-page (4 KiB) pool instead of reserving 64 KiB for fixed history banks.

Each occupied entry records its logical frame and page address. A write scans the metadata for a previously logged page or a free slot. When no free slot exists, a new-page write is rejected **before** modifying live RAM; a write to an already logged page remains possible. The caller can abort the open frame and restore all its original pages. Retiring history requires an explicit confirmed floor; rewind restores and releases pages in reverse frame order. Memory errors quarantine the engine, and reset requires the caller to reinitialize guest memory.

## Run on Linux

```sh
cd experiments/021-shared-page-pool
bash test.sh
# Optional Cyclone V-family technology mapping:
bash synth.sh /tmp/fpgalab-page-pool-synthesis
```

The first test exercises full-memory equivalence under sparse updates, pool exhaustion, abort, selective release, a 24-group randomized replay soak and fault quarantine. A separate small configuration exercises frame-number rollover. The third test boots the shared pool with synthesizable synchronous RAM and reads the recovered state through the arbitrated guest read port. Both comparison synthesis tops expose a guest read port to keep live RAM observable during technology mapping.

Read [RESULTS.md](RESULTS.md) for the measured footprint and tradeoffs. This is a separate memory study; it has not replaced the fixed undo banks in the integrated CPU/network console.
