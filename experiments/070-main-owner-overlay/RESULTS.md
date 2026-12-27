# 070 · Main_MiSTer source overlay — results

![Source overlay and cross-link evidence](evidence.svg)

## Actual application build

The pinned upstream source archive at commit
`0d894524ef78f4253a69269f9c1c3711840bd929` had observed SHA-256
`052f1878c644cf755bb2455d758ed03d77893c96b9ec0d8a349518f82f37a0ac`.
The compiler is the official GCC 10.2.1 Arm GNU-A archive verified in
[069](../069-arm-platform-owner/RESULTS.md).

| Check | Result |
|---|---|
| Unmodified pinned upstream baseline | Full ARM application linked |
| Opt-in overlay clean build | 188 objects; ARM EABI5 application linked |
| Trusted launcher | ARM EABI5 executable linked |
| Default overlay clean build | ARM EABI5 application linked; enabled owner symbols absent |
| Opt-in linked symbols | Poll, invalidation and explicit activation present |
| Overwrite and tampered-anchor rejection | Passed |
| Seven upstream file hashes after preparation | Unchanged |

The full clean builds use the real application, including its existing
scheduler, supported core code and bundled libraries. The local build
artifacts are not part of this repository. The ordinary polling path
and scheduler polling path both receive an owner hook; the upstream
default scheduler configuration was used for the cross-link test.

## Runtime fixture

| Native fixture | Observation |
|---|---|
| 1,000 inactive lifecycle/poll pairs | Zero platform callbacks |
| Unrecognized core, relative path, foreign thread | Refused |
| Pending lifecycle change before activation | Refused |
| Invalidation during first selected input read | Zero stale writes, zero stale select restorations |
| Missing ACK | 256 reads in the failed transaction; bounded, released while still ready |
| Repeated activation after failed ACK | Refused without additional reads |

The test fixture uses only fake platform callbacks. Invalidation is an
atomic saturating event counter; selected transactions reject stale
callbacks and the serialized owner poll observes the event before
servicing the guest again. Reset, reload, effective Button2 assertion
and status bit zero assertion are instrumented. These are identified
hooks, not proof that every possible lifecycle path is covered.

## Qualification boundary

The opt-in entry point has no activation call site in upstream code.
No configuration, path, network listener or guest is automatically
started. Atomic notification does not make the existing Main_MiSTer
GPO state thread-safe: the check/write pair is not a lock over every
upstream access. Whole-application ownership, concurrent callbacks,
reset coverage, the recognized-core activation policy, kernel ABI
and physical timing remain unqualified. The independent open FPGA
framework fitting/electrical gaps documented in 050 remain unresolved.

No Main_MiSTer executable was run, no device was accessed and nothing
was installed or programmed. No upstream repository was modified.
