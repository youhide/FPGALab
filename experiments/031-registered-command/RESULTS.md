# 031 · Registered command boundary — results

The 030 intermediate routed timing path began at the autonomous command
index and reached a CPU restoration-control register enable. The new
PREPARE stage captures command fields before asserting ISSUE. It retains
the same CPU, console, oracle and transactional behavior.

![Registered command capture and three placement trials](evidence.svg)

## Functional equivalence

Two reset-separated simulations retained the exact register and memory
contents and all expected irreversible outputs:

- 50 commands, 16,384 exact RAM words, 38,400 exact pixels and 3,328 exact PCM
  samples, matching 029.
- 50 registered command captures and **20,192 stable ISSUE/WAIT cycles**;
  the monitor checks that a command cannot enter ISSUE without PREPARE.
- Injected mismatch and watchdog timeout still latch FAIL; 32 total
  LED mux selections match. The captured raster is byte-identical to 029.

![Identical final confirmed raster](../029-console-selftest/confirmed.svg)

The command sequence takes 14,259 clocks versus 14,239 in 030; the full
diagnostic remains 77,796 clocks. Actual stage overhead is 20 clocks on this
workload, not a universal per-command latency claim.

## Open-flow route attempts

The same synthesized registered-command netlist was routed with seeds 1,
2 and 3. Each uses the pinned 027 flow on 5CSEBA6U23I7 with a 50 MHz target.

| Seed | Placement | Routed | Final | Exit | Decision |
|---|---:|---:|---:|---:|---|
| 1 | 76.94 | 52.52 | **48.33** | 1 | Reject |
| 2 | 76.28 | 44.18 | **43.44** | 1 | Reject |
| 3 | 72.58 | 49.05 | **46.97** | 1 | Reject |

The best final result is 48.33 MHz, 17.7% above 029's 41.06 MHz and 1.67
MHz below the target. No seed closed the full timing run. Seed 1's routed
52.52 MHz did **not** survive final signoff-model analysis. All candidates
were deleted.

Packed resource counts are 4,970 MISTRAL_COMB, 2,589 MISTRAL_FF, 57
MISTRAL_M10K and 14 MISTRAL_IO. See [measurements.json](measurements.json).
Seed 1's final critical path starts at a checkpoint restore register and
ends at an enable of the rollback controller's working-state register.
The reported path comprises 2.54 ns logic and 18.15 ns routing. This
suggests staging validation separately from wide working-state capture.

No device was programmed. Nothing here qualifies HPS, PLL, I/O electrical
settings or the complete MiSTer wrapper.
