# 069 · ARM platform owner compatibility

Cross-check the composed owner lifecycle and portable trusted launcher
against the upstream Main_MiSTer GCC 10.2.1 baseline. The older GNU
toolchain cannot compile the closefrom spawn extension used by 064;
the standard POSIX/C99 variant from 068 resolves that source
dependency. The C++ owner, launcher and Rust v3 private guest now run
as actual ARMv7 hard-float machine code under QEMU.

```sh
bash test.sh
ARM_CC=arm-none-linux-gnueabihf-gcc ARM_CXX=arm-none-linux-gnueabihf-g++ bash test-arm.sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-rtl-arm.sh
```

The ARM tests require the official Arm cross-toolchain, QEMU user-mode
and the official Rust ARMv7 musl target. QEMU wrappers only bridge child
execution on the Linux development host; no binfmt registration or
system changes are required. The final test drives the actual pinned
hps_io RTL via native Icarus and ARM host processes.

[Study results](RESULTS.md)
