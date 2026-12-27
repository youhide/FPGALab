# 067 · Platform lifecycle composition — results

![Serialized lifecycle activation and fault isolation](evidence.svg)

## Architecture

The platform lifecycle composes a persistent bounded word backend,
one v3 serialized owner and the private guest supervisor. It starts
disabled. An explicit recognized-core decision from the platform is
required even to probe the identity; this is not a scan across
arbitrary loaded cores. A successful read-only v3 identity probe
permits an explicitly requested worker. The owner never automatically
restarts a guest in the consumed lifecycle generation.

The bounded word backend persists for the entire lifecycle. A failed
word, incorrect identity or uncertain select/release poisons that
lifecycle. The selected state is released once when the same observed
hardware generation remains ready. If reset/readiness is lost, the
backend avoids blindly writing old output bits; platform recovery is
responsible for making the bus quiescent. Only an explicitly observed
fresh reset allows reactivation, and old child processes must be
reaped before another guest is admitted. No blocking wait for a worker
is executed from the regular owner poll.

## Verification

| Check | Result |
|---|---|
| Unrecognized core | No bus selection |
| Wrong version despite recognition | Probe rejected and lifecycle poisoned |
| Two explicit fresh supervised guests | Both completed v3 ID transaction |
| Stuck ACK during a guest transaction | Bounded read budget reached, terminal lifecycle, guest closed |
| Attempted restart without reset | Rejected |
| Readiness loss after valid activation | Revokes activation and prevents restart |
| Combined mock acquisitions/releases | Seven / seven |

The fixture runs real local guest processes against the abstract
hardware callback model. The guest closes on fault rather than relying
on an uncertain command response. It does not prove the real Main
register path or timing. Prior 066 actual hps_io simulation and 063
poll-bound tests remain separate evidence.

## Read-only upstream integration audit

Five exact source hashes were checked at Main_MiSTer revision
`0d894524ef78f4253a69269f9c1c3711840bd929`:

- [main.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/main.cpp):
  non-scheduler owner loop and readiness check.
- [scheduler.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/scheduler.cpp):
  separate cooperative polling and UI paths, readiness check, explicit yield.
- [fpga_io.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/fpga_io.cpp):
  core reset, core loading and readiness-loss reset entries.
- [user_io.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/user_io.cpp):
  status transmission and actual button map transmission, including
  keyboard/user reset and OSD masking.
- [offload.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/offload.cpp):
  separate asynchronous work thread.

An eventual integration must poll at a proven quiescent owner point
in both loop modes, invalidate before lifecycle-changing operations,
and account for effective status/button reset values rather than only
one menu call site. The presence of an asynchronous work thread is
explicitly recorded; the static audit cannot prove its handlers never
touch the bus.

No external source was changed. Actual Main integration, runtime
compatibility, full framework fitting, physical CDC/I/O and on-device
acceptance remain unqualified. No board was accessed.
