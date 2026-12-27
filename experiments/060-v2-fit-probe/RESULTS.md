# 060 · Version 2 fit probe — results

![Offline functional and modeled timing checks](evidence.svg)

## Scope

This probe isolates the v2 transport and full original console from the
unsupported portions of the official MiSTer system framework. The raw
HPS GP primitive carries a diagnostic word, select, file-mode and
request toggle. A two-register request synchronization and held data
capture drive the extension. The response data is registered one
complete edge before its acknowledgement toggle. The actual GP mailbox,
v2 extension, pooled CPU/rollback, scaled presenter and 044 nominal
sample pacer remain in the path.

The diagnostic raw port is intentionally separate from the actual
hps_io integration validated in 059. The pinned framework's missing
HPS/PLL identifiers and I/O constraints are still unresolved.

## Functional simulation

| Check | Result |
|---|---:|
| Raw diagnostic word transfers and staged ACKs | 12,903 each |
| Acknowledged GP segments | 860 |
| Mailbox bus operations | 430 |
| Exact register words | 8 |
| Actual scaled raster pixels checked | 307,200 |
| PCM samples checked | 256 |
| Diagnostic mux checks | 2,048 |

The test asserts that reply data never changes on the same observed
edge as its acknowledgement toggle. A real step, confirmation and
render produce exactly the existing independent reference state and
pixels. PCM comparison uses actual sample-ready handshakes.

## Offline open-flow route (seed 3)

| Timing model stage | Reported clock |
|---|---:|
| Initial | 55.60 MHz |
| Intermediate | 56.43 MHz |
| Final signoff model | 50.95 MHz |

All three reported stages met the requested 50 MHz and the process
returned zero. The model's final margin is only 1.9%; do not treat it
as generous timing headroom. The route mapped 57 M10K, 5,536 packed
combinational cells, 3,277 flip-flops and one raw HPS GP hard block.
The accepted output hash and exact utilization are recorded in
[measurements.json](measurements.json). No generated hardware image
is included.

This is one accepted placement of the diagnostic topology on
5CSEBA6U23I7 using the source-built tools established in 027. No claim
is made about the full official framework, physical timing, pin
configuration, metastability, or device programming. The CDC bundled
hold and electrical constraints must be verified independently on the
eventual platform. No board has been accessed.
