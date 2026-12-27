# 039 · ARMv7 Linux execution — results

![ARMv7 cross-build and two-host emulated execution](evidence.svg)

## Cross-build

The official Rust targets were installed using rustup (rustc 1.103.0-nightly, commit 6f5af70d5, 2026-12-25). The GNU hard-float
ARMv7 target successfully compiled the release GP driver library and
type-checked the netplay harness. The musl hard-float target produced
self-contained static PIE test and program executables using rust-lld.
Inspection reported ELF32 ARM, EABI5 and hard-float ABI. No actual ARM system
libraries or MiSTer device files were accessed.

The QEMU package was Debian's official qemu-user 10.0.13, extracted locally
without installing a system package or registering binfmt handlers. Its
archive SHA-256 matched the Debian package index:
`ca6ede739327a20ae5a3498230c8a3a9a072c586e131bc6bcc1201eb1725e336`.

## Execution on Linux

Each ARM executable ran under QEMU user mode with `-cpu cortex-a9`.
The source RTL is compiled with native Icarus and runs as a host subprocess;
the GP codec, mailbox driver and UDP host logic execute as ARM machine code.

The seven Rust unit tests passed under emulation. The 12-command
driver/RTL integration also reproduced its native results: 1,060 GP
segments, 482 reads, 48 writes and 225 recovered uncertain port receipts,
with an exact corrected checkpoint.

An ARM-compiled two-host netplay process then ran the same end-to-end
scenario as 038. Measured optional-script run:

| Quantity | Result |
|---|---:|
| GP segments | 9,970 |
| RTL mailbox reads | 4,313 |
| RTL mailbox writes | 672 |
| Uncertain raw port receipts recovered | 2,131 |
| Mailbox-level retries | 278 |
| Dropped UDP datagrams | 256 |
| Exact checkpoints | 12 |
| Exact RAM words | 49,152 |
| Exact confirmed pixels | 230,400 |
| Exact PCM samples | 7,168 |

The 038 invariants were retained: each logical bus operation produced two
GP segments, no extra bus transfer was permitted for held retries, and
both peers remained within the four-frame speculation/acknowledgment
windows. A separate manual ARM run also converged.

This is cross-architecture execution on an emulated userspace CPU, **not
physical ARM/HPS access, performance measurement or proof of MiSTer OS
compatibility**. A concrete HPS register backend, electrical constraints,
physical timing and controlled first-board qualification remain separate.
