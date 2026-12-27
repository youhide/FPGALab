# 049 · ARMv7 MiSTer host execution

Run the latest MiSTer extension codec, paced mailbox driver and serialized
UIO session boundary as actual ARMv7 hard-float machine code in QEMU
Cortex-A9 user-mode emulation. The native Linux RTL process verifies the
complete host-to-console command path; the optional pinned template runs the
actual hps_io logic.

```sh
rustup target add armv7-unknown-linux-musleabihf
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-arm.sh
```

Additional prerequisite: QEMU ARM user mode (set QEMU_ARM if needed). No
physical HPS registers or device files are accessed. See [RESULTS.md](RESULTS.md).
