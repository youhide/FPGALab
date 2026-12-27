# 063 · Bounded owner-word handshake — results

![Handshake deadline and owner cleanup evidence](evidence.svg)

## Finding

The pinned upstream [fpga_io.cpp](https://github.com/MiSTer-devel/Main_MiSTer/blob/0d894524ef78f4253a69269f9c1c3711840bd929/fpga_io.cpp)
has two ACK wait loops in its regular word transfer without explicit
time/read bounds. FPGA readiness loss follows a separate reset path.
A stuck ACK while readiness remains asserted can therefore block the
owner's word callback indefinitely. This matters because 062's socket
polling is nonblocking only outside the hardware transaction.

The original bounded component requires an idle strobe/ACK, establishes
payload before asserting strobe, and checks both cumulative read count
and monotonic elapsed time during ACK assertion and deassertion.
An observed reset/readiness loss invalidates the old epoch immediately.
Only while the same epoch was last observed ready does a timed-out
assertion lower the outstanding strobe. The driver becomes terminally
poisoned. The platform owner must retain that poison across new guest
connections and re-establish a genuinely fresh epoch before reuse.

Callbacks preserve unrelated output/control bits. The exercise contains
no hardware register addresses, device mapping or independent HPS
ownership. It is a source-level design for integration inside the
existing owner, not a physical low-level driver.

## Verification

| Case | Result |
|---|---|
| Valid handshake | Exact reply; unrelated control bits preserved |
| ACK never asserts / never deasserts | Finite eight-read budget, terminal poison |
| Already-selected strobe / stale ACK | Reject before writes |
| Owner generation changes | Five read and three write boundaries checked |
| FPGA unready signal | Five read boundaries checked |
| Time budget and backward clock | Terminal failure |
| Zero configured read budget | Reject before access |
| Local C++ owner IPC with stuck ACK callback | Eight reads, three output operations, one acquisition and one release; broken reply |

The ordinary C++14 suite and the address/undefined-behavior sanitizer
run passed. LeakSanitizer is disabled in the constrained test runner;
this is not a claim of a separate leak-analysis result. The pinned
source hash audit reproduced both unbounded ACK loops, rather than
assuming every upstream word callback is bounded.

## Limits

The budget bounds poll iterations and checks elapsed time between
callbacks; it cannot bound an individual hardware access that fails to
return. A physical readiness change unobserved by the owner is outside
this model. After observed generation loss, stale output register writes
are deliberately avoided; recovery/release is the existing platform
owner's responsibility. The 062 compile-only direct SPI callback is
not a deployable bounded backend; the deadline-aware logic must be
integrated into the actual Main_MiSTer owner and lifecycle path first.
Full framework fitting, electrical signoff and physical validation
remain unqualified. No board has been accessed.
