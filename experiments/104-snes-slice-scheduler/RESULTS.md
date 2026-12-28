# Study 104 results

![Measured input correction and atomic capacity abort](evidence.svg)

Linux Icarus Verilog 12.0; the original CPU, device and
memory owner are instantiated together and default test
entry point passed.

| Check | Observed |
|---|---:|
| Coordinator commands | 13 |
| Successful boundary publications | 9 |
| Actual CPU boundary steps including aborted work | 74 |
| Context event pulses before CPU steps | 9 |
| Complete canonical image checks | 2 × 49,280 words |
| Additional directed physical word checks | 6 |
| Total physical word comparisons | 98,566 |
| Final slice / confirmed floor | 5 / 4 |

The first four eight-step slices sample controller 1
through actual $4016 register writes and reads. Their
four WRAM result bytes initially form `01 00 01 00`.
A fifth speculative slice is rejected at the four-slice
window. The controller rewinds to boundary 1 and restores
the saved context, then replays slices 2–4 with corrected
controller inputs. The bytes now read `01 01 00 01`.
All 49,280 physical words are independently compared,
not just the changed bytes. The command test checks that
the published CPU/device/frame outputs remain unchanged
throughout work until a boundary is published.

After confirming boundary 4, a rewind behind the floor
is rejected. The integration deliberately uses an
eight-page owner. A twelve-step command attempts six
distinct WRAM page writes; after five pages are allocated,
the next instruction would lack the four-page admission
reserve. The controller aborts the open journal frame,
restores CPU/device/input context, returns rejection and
preserves the complete canonical image and previously
published boundary. The test then retries eight steps:
four pages are written and boundary 5 publishes.
This verifies safe retry at a slice boundary after
capacity preflight, not recovery from a partially
executed CPU instruction or real hardware failure.

The nine event pulses are emitted before, never during,
the first step of an accepted slice (including the slice
later aborted). This demonstrates ordering and restored
context, not measured raster coordinate timing. The
underlying I/O interrupt behavior is studied separately
in Study 101.

The four-write admission budget is derived from the
current instruction implementation's boundary write
paths (including the four-byte native interrupt stack);
it is not a formal bound for a complete 5A22 or future
DMA/multiwriter system. Any actual owner failure remains
sticky and cannot publish a false boundary. Physical
timing, frame raster, complete peripherals, network
ownership and official MiSTer framework fitting are
still separate requirements. No hardware was accessed.
