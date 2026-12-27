# 062 · Local MiSTer bus-owner IPC

The Rust console host must not independently map or drive the physical
HPS bus. This study moves v2 transaction execution behind a C++ owner
interface on the same serialized thread that owns normal UIO operations.
An already-connected local Unix stream carries one bounded request and
reply at a time. The owner remains nonblocking at the IPC layer and
never keeps a selected transaction across owner-loop ticks.

Run `bash test.sh` for the C++/Rust local socket fixtures. With the exact
pinned Main_MiSTer headers, `bash test-header.sh /path/to/headers` checks
the original callback boundary at compile time. With the pinned
Template_MiSTer checkout:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-rtl.sh
```

This exercises a genuine sequence-zero STEP through a C++ owner, local
IPC, Rust host, v2 extension, reduced PCM candidate and actual hps_io
RTL. The simulator remains local. No service is deployed, no upstream
files changed, and no hardware is accessed.

[Study results](RESULTS.md)
