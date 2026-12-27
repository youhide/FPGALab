# 056 · Reset-fenced MiSTer extension — results

![Active-frame reset testing](evidence.svg)

## Finding and change

A core reset can occur while a host transaction is selected. The previous
extension decoder cleared its phase to FIRST during reset, permitting a
following word of the interrupted transaction to resemble a new extension
prefix. The legacy test deliberately holds select across reset and
demonstrates that the old bridge claims a stale F6A1 prefix.

The new decoder clears authorization on reset and waits through an
eight-edge startup counter, requiring a subsequently observed idle
bus before it rearms. The existing GP synchronizer primes during this
interval. The normal command framing, payload-before-toggle behavior,
idempotence and identity response are unchanged. An owner that sees a
reset must release select, reconcile outstanding operations and establish
a new application session; this guard does not recover an already
executed command or replace sequence/epoch handling.

## Verification

| Configuration | Active-frame resets | Stale words ignored | Fresh GP commands acknowledged |
|---|---:|---:|---:|
| Direct bridge and GP echo | 48 | 384 | 48 |
| Full console wrapper with pinned actual hps_io RTL | 48 | 384 | 48 |

The test varies when reset occurs before first, after prefix or after
low-word acceptance; it varies the deassertion-to-stale-word delay,
then presents valid-looking command prefixes while select is still held.
Nothing publishes to GP before idle is observed. Following a new
transaction boundary, the ID exchange and a legal GP read succeed.
The original 043 regression also passed against the revised module:
256 fresh publications, all 256 exact retries idempotent, and partial,
file and ordinary frames isolated.

The full previous 045 wrapper regression also passed in all four
configurations (stub/actual hps_io, default/optional ports). Each
configuration reproduced 3,740 GP segments, 1,870 bus operations,
307,200 exact raster pixels and 256 PCM samples. In total, 1,228,800
pixels, 1,024 samples and 6,447,192 paced audio-output checks passed.

The optional build preparation verifies all 78 pinned upstream files.
It replaces only the local extension in the separate 045 candidate
and records the replacement hash and revision; all 18 local source
hashes were checked against the final manifest. The simulation compiles
that prepared replacement alongside the actual pinned framework
interface. The manifest remains hardware-unqualified.

## Limits

This is a synchronous RTL proof for a host transaction held across the
core reset. It does not test electrical reset sequencing, metastability,
actual HPS owner synchronization, the complete platform fitting path,
or uncertain commands committed before reset. The complete framework
qualification gate and physical acceptance are still required.
No board has been accessed.
