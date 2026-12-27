# 064 · Supervised private guest — results

![Private inherited endpoint and lifecycle verification](evidence.svg)

## Architecture

An owner-launched worker is simpler to isolate than a general local
listening service. A Linux Unix socketpair is created only for a
specific explicitly selected executable. The parent uses posix_spawn
without a shell, passes one connected endpoint at descriptor 3 and a
minimal environment, and closes higher inherited descriptors with the
GNU libc closefrom spawn action. There is no filesystem socket path or
local service accepting arbitrary client connections. Ordinary stdin,
stdout and stderr remain available. The owner must choose a trusted
absolute guest executable; this component does not discover or approve
arbitrary programs.

Each lifecycle generation admits one explicit guest launch. A disconnect
or crash does not permit a new guest to adopt the previous generation.
Owner polling is nonblocking and checks the child with waitpid WNOHANG.
On observed generation change or cancellation it closes the IPC
endpoint, gives its own child one second to exit, then sends SIGTERM,
and sends SIGKILL after two seconds if it remains alive. It never
automatically launches a replacement. A reaped child's PID is not
reused as a cancellation target.

## Verification

| Fixture | Result |
|---|---|
| Two explicit fresh guests | Both completed a selected transaction, both released |
| Repeated start in active or consumed generation | Rejected |
| Parent high non-CLOEXEC descriptor | Not inherited by guest; other tested descriptors closed |
| Owner generation advances after third spawn | Old private endpoint invalidated; guest exited and reaped |
| Deliberately non-cooperative fourth guest | Bounded shutdown sends terminal signal and reaps child |
| Actual C++ supervisor, Rust worker and pinned hps_io RTL | Sequence-zero STEP matched |
| Actual RTL cleanup | 94 exclusive sessions, 374 words, 19 reads, 4 writes; every session released |

The guest program uses the 062 fixed-length IPC protocol, 057 v2
extension and the 061 source candidate. The C++ owner drives only the
native RTL test subprocess. The diagnostic simulation advances bounded
clock intervals while deselected.

## Limits

The closefrom spawn action is a GNU libc extension verified on the
Linux test environment. Its availability and appropriate equivalent on
the actual MiSTer runtime must be verified before integration; there is
intentionally no unsafe fork fallback. The [068 study](../068-portable-guest-launcher/RESULTS.md) provides a standard POSIX spawn plus trusted C99 launcher variant. This is a private process
boundary, not an externally reachable service, authorization framework,
or sandbox for untrusted executables. The owner must report lifecycle
generation changes, use the deadline-aware word callback, and choose
when a recognized core is safe to attach. Full framework fitting,
physical CDC/I/O and physical validation remain unqualified.
No board has been accessed.
