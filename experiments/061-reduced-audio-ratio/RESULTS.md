# 061 · Reduced audio rate ratio — results

![Exact PCM equivalence and resource reduction](evidence.svg)

## Architecture

For a phase accumulator stepped by S at each clock and reduced by C at
each output event, let G = gcd(C,S). Starting at zero, every reachable
phase is a multiple of G. Tracking phase/G with step S/G and modulus
C/G therefore preserves every sample-enable decision, including the
first event after reset. The arithmetic is constant-folded at elaboration;
the synthesized circuit does not implement variable division.

At the nominal 50 MHz/48 kHz ratio, G is 16,000, yielding the exact
reduced ratio 3,125:3. The reachable phase uses 12 bits instead of 26.
Zero, negative or oversampled rate parameters are explicitly unsupported.

## Verification

Five independent rate combinations (50 MHz/48 kHz, 25 MHz/44.1 kHz,
12 MHz/12 kHz, 13/5 and equal 1,000/1,000) compared the original and
reduced output at every simulation cycle using varied valid/sample
values and repeated resets. All 5,000,015 cycle-level comparisons
passed. The previous million-clock test still produced exactly 960
sample enables, with 1,041/1,042-cycle gaps, 549 consumed samples,
411 explicit silence ticks and the same reset phase.

## Isolated Cyclone V mapped resources

| Resource | Original | Reduced | Reduction |
|---|---:|---:|---:|
| Phase accumulator bits | 26 | 12 | 53.8% |
| Mapped flip-flops including PCM register | 42 | 28 | 33.3% |
| Mapped ALUTs incl. arithmetic | 90 | 54 | 40.0% |
| Arithmetic ALUTs | 53 | 24 | 54.7% |

The exact Yosys mapped-cell inventory is in [synthesis.json](synthesis.json).
This is isolated synthesis, not full-device placement, physical sample
clock measurement or a report on final framework timing.

The source-only prepared candidate retains the 057 v2 extension and
replaces just the copied PCM pacer, recording the new source hash.
All 18 final local hashes matched the manifest. The 12-command v2
Rust host run passed against actual pinned hps_io with the revised
pacer: 2,279 selected sessions all released, 322 reads, 48 writes,
113 uncertain word receipts recovered and exact corrected registers.

The full board framework, I/O and physical timing remain unqualified.
No hardware was accessed.
