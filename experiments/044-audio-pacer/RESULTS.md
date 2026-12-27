# 044 · Fractional PCM pacing — results

![Nominal 48 kHz sample-enable accumulator](evidence.svg)

The pacer operates entirely in one 50 MHz clock domain. A fractional
accumulator adds 48,000 per cycle and subtracts the clock rate at each sample
boundary. Its ready pulse consumes exactly one available confirmed PCM
sample. Between boundaries the 16-bit output is held. With no sample
available it emits silence at the next boundary.

The Linux test exercises 1,000,000 clocks (20 ms nominal time) with a
deterministic mix of valid samples and gaps. It observed:

- 960 exact sample enables, equivalent to nominal 48 kHz.
- Every consecutive gap was 1,041 or 1,042 source clocks.
- 549 accepted input samples and 411 explicit silence ticks, all exact.
- Held output value was compared after every clock.
- Reset silenced output and restarted the fractional timing phase.

No actual audio hardware or speaker was accessed. The source clock's
physical accuracy and framework DAC/HDMI behavior are separate.
