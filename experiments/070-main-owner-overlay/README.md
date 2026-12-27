# 070 · Main_MiSTer source overlay

The portable owner and guest launcher from 069 now compile against the
actual pinned upstream userspace application, not just its isolated
interfaces. This experiment prepares a local source overlay; it does
not publish a fork, modify upstream, install an application, or enable
a guest on a device.

The source input is [Main_MiSTer at 0d894524](https://github.com/MiSTer-devel/Main_MiSTer/tree/0d894524ef78f4253a69269f9c1c3711840bd929).
Preparation checks seven pinned source hashes, refuses an existing
output path, and preserves the original tree and its notices.

```sh
export MAIN_MISTER_DIR=/path/to/pinned/Main_MiSTer
bash test-overlay.sh
# Put official Arm GNU-A 10.2-2020.11 binaries on PATH first.
bash build.sh /path/to/new/local-overlay
```

The build requires the pinned upstream source, its bundled libraries,
GNU Make, Python 3 and official ARM GCC 10.2.1. The native fixture
requires a C++14 compiler. Default and opt-in cross-builds use distinct
output directories. Build output is local only; never execute or
install these artifacts.

The opt-in overlay adds owner polling adjacent to user I/O polling
and lifecycle invalidation before identified reset/reload paths.
It adapts the existing platform GPI/GPO and SPI-select helpers; it
does not introduce a second register mapping. An activation entry
point is compiled only in the opt-in build, but has no upstream
caller. The native fixture exercises inactive polling and failure
fencing without accessing hardware.

[Study results](RESULTS.md)
