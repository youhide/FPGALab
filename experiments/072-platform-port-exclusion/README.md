# 072 · Platform port exclusion

The quiescent guard in 071 detects a selected port but cannot protect
against a foreign thread entering legacy GPO/GPI routines between the
check and a write. This source overlay gives the opt-in owner and pinned
legacy port access paths a shared exclusion gate.

Legacy accesses retain their nested call graph. Owner grants use a
nonblocking try-lock and reject same-thread recursive entry, including
a cooperative coroutine suspended inside a legacy scope. Long lifecycle
paths suspend owner admission without holding a mutex across file I/O,
worker joins or application restart.

```sh
export MAIN_MISTER_DIR=/path/to/pinned/Main_MiSTer
bash test-overlay.sh
# With the official GCC 10.2.1 cross-toolchain on PATH:
bash build.sh /path/to/new/local-overlay
# Optional ARM machine-code concurrency test (requires QEMU user-mode):
bash test-arm.sh
```

The source is a local-only composition of the 070 and 071 overlays.
The original upstream source remains unchanged. Default builds do not
include the owner; opt-in builds still have no activation call site.

[Study results](RESULTS.md)
