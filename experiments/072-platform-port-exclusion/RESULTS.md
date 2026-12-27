# 072 · Platform port exclusion — results

![Platform port exclusion and concurrency evidence](evidence.svg)

## Source integration

The pinned `fpga_io.cpp` contains raw, cached and fast-path access to
the GPO/GPI port. The new gate encloses 23 port/mapping function scopes,
including the fast block transfers and internal bridge/configuration
operations. Four longer reset/reload/restart paths suspend owner admission
without retaining a mutex across their blocking work. The final reboot
register write and two reset-sensitive user I/O command paths also
participate.

The owner takes one nonblocking grant around the quiescent check and the
entire owner poll or explicit activation. Legacy entry points can nest;
legacy helper calls from the granted owner can also nest. A second owner
grant is refused, including a same-thread attempt inside a legacy scope.
While admission is suspended or a foreign thread owns the port, a
reap-only guest poll does not enter the legacy readiness callback.

## Native concurrency evidence

| Fixture | Observed result |
|---|---|
| Nested legacy and owner scopes | Same-thread owner reentry refused |
| Long lifecycle suspension | Other legacy worker entered and joined without deadlock |
| Held foreign legacy lock | 10,000 owner try-locks immediately refused (0 ms rounded) |
| Foreign legacy attempt during owner grant | Waited until owner released |
| Concurrent synthetic state transactions | 20,000 owner transactions; 1,480 legacy accesses |
| Contended owner attempts | 756 deferred in the measured run |
| Observations of synthetic intermediate state | Zero |
| Earlier runtime and supervised child checks | Passed again |

The access and contention counts are from one observed execution; they
vary with host scheduling. The invariant is that protected intermediate
state is never observed, not a target count or performance guarantee.

## ARM machine-code concurrency

The same fixture was cross-compiled as a dynamically linked ARMv7
hard-float executable, matching the upstream userspace linkage, and
executed three times with the official toolchain sysroot under QEMU
Cortex-A9. The initial static executable failed during thread
creation/join; an independent minimal statically linked C++ thread
smoke test also failed in this environment. The dynamic
pthread smoke test passed. That distinction is an environment/linkage
observation, not a claim about physical hardware.

| Dynamic ARM run | Owner transactions | Legacy accesses | Deferrals | Intermediate observations |
|---|---:|---:|---:|---:|
| 1 | 20,000 | 3,431 | 2,270 | 0 |
| 2 | 20,000 | 2,771 | 2,030 | 0 |
| 3 | 20,000 | 4,500 | 2,124 | 0 |

All three refused 10,000 busy grants in addition to the mixed
transactions. ARM execution confirms the fixture on the selected
toolchain/emulation path, not the platform's physical port.

## Official cross-link

The final opt-in overlay and trusted launcher linked as ARM EABI5
executables using the official GCC 10.2.1 toolchain. The default overlay
also cross-linked, without enabled owner/gate symbols. No generated
application was executed or installed. No upstream repository changed.

## Qualification boundary

The shared gate is a candidate for the identified in-process port
accessors at the pinned revision. It does not prove exclusivity against
other processes, kernel drivers, external reconfiguration or unreviewed
paths. It deliberately does not repair legacy-vs-legacy command
interleaving, nor does it bound the original upstream ACK loops.
Recognized-core activation remains unwired and the complete board
framework, electrical constraints and physical behavior remain
unqualified. No device was accessed or programmed.
