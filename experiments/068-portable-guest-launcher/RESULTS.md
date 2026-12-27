# 068 · Portable trusted guest launcher — results

![Descriptor cleanup before guest execution](evidence.svg)

## Motivation

Main_MiSTer's pinned build declares a GNU C++14 toolchain. The GNU
libc-specific closefrom spawn action in 064 is not guaranteed on an
older embedded runtime. Rather than guess compatibility or fall back
to a multithreaded parent's unsafe fork path, this variant uses standard
POSIX spawn actions and a minimal single-thread C99 launcher. The
launcher is explicitly trusted original code, not an arbitrary plugin.

The owner creates a private socketpair, duplicates the child's endpoint
to descriptor 3 and spawns the known launcher. The launcher checks
that fd 3 is a connected Unix stream, enumerates `/proc/self/fd`,
closes all descriptors >=4 excluding the inventory directory itself,
then rechecks the inventory. If inventory, connection or descriptor
validation fails, it exits without executing the guest. The launcher
uses an explicit absolute guest executable, no shell, and minimal
environment. The actual guest inherits ordinary stdio and the private
endpoint, not other tested owner descriptors.

The trusted launcher may momentarily inherit other descriptors before
closing them. No untrusted guest code runs until cleanup succeeds.

## Verification

| Check | Result |
|---|---|
| Native C99 / C++14 compilation | Passed with strict warnings |
| Deliberately inherited high descriptor | Closed before guest execution |
| Relative guest path or invalid descriptor 3 | Rejected |
| Two successful fresh guest lifecycles | Both selected transactions released |
| Old generation guest | Invalidated, exited and reaped |
| Non-cooperative guest | Bounded cancellation escalated and reaped |
| Actual pinned hps_io v3 test | Old unreported-reset guest refused; new epoch STEP passed |
| Actual RTL bus sessions | 100 released, 396 words, 19 reads, 4 writes |

The private-owner RTL fixture uses the same 065 source candidate and
066 v3 Rust client. After arming, the old guest encounters an unreported
soft reset and exits; the owner advances its generation explicitly
before the next guest, which executes the exact sequence-zero STEP.

## Limits

This removes a recent GNU libc spawn-extension dependency from the
source path, not every possible embedded runtime constraint. It requires
Linux procfs, standard POSIX spawn/file operations and a trusted installed
launcher and guest executable. The separate [069 study](../069-arm-platform-owner/RESULTS.md) verifies the exact GCC 10.2.1 ARM cross-build and QEMU path. Actual MiSTer runtime compatibility remains unverified. Full framework fitting,
real bus owner integration and on-device acceptance remain separate
gates. No hardware or external repository was accessed or modified.
