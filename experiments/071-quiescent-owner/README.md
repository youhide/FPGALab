# 071 · Quiescent owner admission

Study 070 cross-linked the portable owner into a pinned MiSTer
application but did not prove that the poll boundary is safe. In the
actual framework, OSD and FPGA transfers can select the same port,
and cooperative scheduling can occur from paths outside the primary
poll loop. This experiment refuses to acquire an occupied or strobed
port and separates guest request processing from process supervision.

```sh
export MAIN_MISTER_DIR=/path/to/pinned/Main_MiSTer
bash test-overlay.sh
# With the official GCC 10.2.1 cross-toolchain on PATH:
bash build.sh /path/to/new/local-overlay
```

The overlay derives from 070. It preserves the pinned source and does
not change the original project. The opt-in runtime remains uncalled
by default; compiled executables are local-only artifacts.

[Study results](RESULTS.md)
