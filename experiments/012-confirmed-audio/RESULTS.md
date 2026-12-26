# Study 012 · Rollback-safe confirmed audio events

## Actual output trace

![Measured 896-sample waveform with frame and event labels](waveform.svg)

[Download the captured non-musical PCM test signal](test-pulses.wav). The plot is generated from the simulator's signed sample output. This is not a physical recording.

## Method

- Linux x86-64 and Icarus Verilog 12.0.
- Instantiate an eight-frame event history with two event kinds per frame, resetting the 32-bit frame index to `0xfffffffc` to exercise wraparound.
- Submit events out of order, overwrite speculative predictions, replace predicted sounds with explicit empty masks, attempt confirmation of missing/out-of-order frames, and repeat both stale writes and stale confirmation.
- Confirm frames consecutively. The sink uses a deterministic falling-amplitude bipolar pulse consisting of 128 signed samples per accepted event, with a different polarity interval for the two event kinds. It is a test instrument rather than music.
- Independently check every event tag/kind and every sample value/index. Insert periodic sample backpressure, which also stalls the event sink while a pulse is being emitted, and assert both payloads remain stable while waiting.
- Queue an unconfirmed event immediately before reset, then check that it is discarded and that the new session cannot confirm an empty, unwritten frame.

## Results — 2026-12-26

| Metric | Result |
|---|---:|
| Gate commands tested | 28 |
| Rejected invalid/stale commands | 6 |
| Confirmed events emitted exactly once | 7 |
| Exact signed PCM sample comparisons | 896 |
| Event backpressure cycles | 986 |
| Sample backpressure cycles | 299 |
| Frame-counter wraparound and slot reuse | Passed |
| Replacement of speculative events / explicit empty frames | Passed |
| Pending event reset isolation | Passed |
| Observed speculative, duplicated, missing or reordered output events | 0 |

Actual accepted sequence:

| Confirmed frame (hex) | Event kind(s) |
|---|---|
| fffffffc | 0, 1 |
| fffffffd | 1 (corrected from 0) |
| fffffffe | 1 |
| ffffffff | none |
| 00000000 | none (corrected from two events) |
| 00000001 | 0 |
| 00000002 | none (corrected from one event) |
| 00000003 | 1 |
| 00000004 | 0 |

## Interpretation

The test supports a separate output-commit policy for event-oriented audio: corrected predictions cannot reach the sink before confirmation and accepted events are not reissued by repeated confirmation. The sample test proves the ready/valid data path for its scripted events only. It does not demonstrate console APU emulation, frame-accurate sound scheduling, realistic audio quality, actual latency or clock-domain crossings. A future physical path must handle continuous sample timing, buffering and output recovery in addition to this logical gate.
