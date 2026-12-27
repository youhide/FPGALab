# 069 · ARM platform owner compatibility — results

![Cross-target owner and guest evidence](evidence.svg)

## Toolchain compatibility

The pinned Main_MiSTer Makefile specifies GCC 10.2.1. The official
Arm GNU-A 10.2-2020.11 x86-64 Linux-to-ARM hard-float toolchain was
obtained from [Arm's published download endpoint](https://armkeil.blob.core.windows.net/developer/Files/downloads/gnu-a/10.2-2020.11/binrel/gcc-arm-10.2-2020.11-x86_64-arm-none-linux-gnueabihf.tar.xz).
The archive matched the published MD5
`14f706db78cfb43aafed9056174572b0`; its observed SHA-256 was
`102825ae56c9e00142d06f35d2bdd3299edb6060e84a275a25b095e66fd3fc2a`.
The toolchain reports GCC 10.2.1 20201103.

Compilation of the earlier 064 GNU closefrom spawn action failed
because that declaration is not present in this target library.
The 068 standard POSIX spawn and trusted C99 launcher compiled with
strict C99/C++14 warnings. This is a reproduced target compatibility
problem, not a speculation based on the compiler's age.

## Native and cross-target results

| Fixture | Native | ARMv7 under QEMU |
|---|---:|---:|
| Composed owner lifecycle: acquisitions/releases | 7 / 7 | 7 / 7 |
| Wrong core, stuck ACK and readiness loss | Passed | Passed |
| Two fresh supervised guest transactions | Passed | Passed |

The ARM C99 launcher and C++ owner are static ARM EABI5 executables,
built for ARMv7-A hard-float. QEMU 10.0.13 Cortex-A9 executes them as
ARM machine code. Child wrapper scripts invoke QEMU on their ARM
executables because the development host does not register an ARM
binfmt handler. They are not component code or deployed scripts.

The optional integrated test additionally cross-builds the v3
Rust guest with the official ARMv7 musl target. Both the C++ owner
and trusted launcher execute ARM code and the child runs the ARM
Rust binary. Native Icarus runs the actual pinned hps_io RTL. The
unreported core reset invalidates the old guest at epoch 1; only a
fresh explicit owner generation launches the next guest, which
arms core epoch 2 and completes one sequence-zero STEP. All 100
selected sessions are released, with 396 word transfers, 19 bus
reads and four writes.

No runtime code was linked into the actual Main_MiSTer application.
The ARM cross-target proof does not certify the live MiSTer kernel,
full framework fitting, physical timing, electrical configuration,
reset observation or actual owner hook integration. No device was
accessed or programmed.
