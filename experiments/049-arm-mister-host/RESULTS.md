# 049 · ARMv7 MiSTer host execution — results

![Cross-compiled MiSTer extension host verification](evidence.svg)

The 046, 047 and 048 Rust libraries were cross-built as static hard-float
ARMv7 test executables using the same official Rust musl target and
QEMU Cortex-A9 user-mode emulator as study 039. All **13 unit tests** passed
(5 extension codec, 3 paced polling, 5 serialized session tests).

The two release host programs also ran as actual ARM ELF32 machine code
under emulation, driving native Icarus processes with the real pinned
upstream hps_io RTL. The 045 preparation verified 78 external and 18
original files first.

| ARM-emulated host test | Paced polling | Serialized UIO |
|---|---:|---:|
| Exact mailbox commands | 12 | 12 |
| UIO frames/sessions | 2,296 | 2,236 |
| RTL reads | 323 | 324 |
| RTL writes | 48 | 48 |
| Uncertain receipts recovered | 135 | 82 |

Both tests reproduced the same exact corrected register state and native
measurements. The serialized test also verified that every acquired bus
session was released. The paced test reproduced 117 waits totaling 10,620
nominal microseconds.

No physical OS version, MMIO timing, electrical setup or device deployment
is implied. The native HDL simulation models the HPS transactions, and the
QEMU process executes only the original ARM host code. A concrete actual
platform bus-owner integration remains separate.
