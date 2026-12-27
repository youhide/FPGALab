# 039 · ARMv7 Linux execution

The Rust GP driver and two-peer netplay harness are prepared for the 32-bit
ARM Cortex-A9 architecture used by Cyclone V SoC devices. This experiment
does not access a physical HPS device.

The GNU hard-float Rust target is compiled/type-checked. The separate
official musl target links static PIE ARM executables and executes them
under QEMU user-mode Cortex-A9 emulation on the Linux workstation. The
RTL subprocesses still run natively on the host.

Requirements: the usual Rust/Icarus/Python/Bash lab tools, QEMU ARM user-mode
emulator, and the two official Rust targets:

```sh
rustup target add armv7-unknown-linux-gnueabihf armv7-unknown-linux-musleabihf
bash test-arm.sh
```

Set `QEMU_ARM` if qemu-arm is not on PATH. The optional cross-target test is
kept separate from the default native Linux regression because the extra
ARM toolchains and emulator are required.

See [RESULTS.md](RESULTS.md). An emulated ARM executable is not a physical
MiSTer deployment or an ARM MMIO implementation.
