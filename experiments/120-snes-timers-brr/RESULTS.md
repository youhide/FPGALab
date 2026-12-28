# 120 · Results: timers, DSP configuration and raw BRR codec

![Actual raw BRR diagnostic waveform](evidence.svg)

| Verification | Result |
|---|---:|
| Original ROM instruction boot slices | 101 |
| Original uploaded ARAM bytes | 596 exact |
| Actual independently compared CPU/SPC response | 11 bytes exact |
| Integrated physical word checks | 263,300 |
| Integrated modeled master / APU ticks | 139,318 / 6,642 |
| Actual ARAM reads / writes including replay | 531 / 846 |
| Fabric holds with no conflicting master tick | 28,347 |
| BRR integer arithmetic cases | 131,072 exact |
| Actual decoded raw samples from confirmed ARAM | 64 exact |
| Combined device checkpoint | 2,027 bits |

The retained timer module models two 128-tick divisors and one 16-tick
divisor, a continuously advancing nominal phase while active, per-timer
enabled divider stages and four-bit read-clear output. Standalone tests
verify a free-running disabled phase, rising enable, repeated enable
without reset, zero target meaning 256 prescaled ticks, four-bit wrap,
read-clear and mid-count checkpoint restoration. Timer reads while
the modeled timer is incrementing use the defined read-clear ordering;
physical coincidence timing is not qualified.

The original 65C816 uploads three blocks through the clean-room APU
protocol (original SPC code: 300 bytes; separate data: 4 bytes; sample
directory + original diagnostic BRR bytes: 292 bytes), then executes
the actual SPC700 program. The program polls and verifies each timer's
first output of one and its subsequent cleared output of zero, then
configures the actual F2/F3 DSP parameter path. The independently
compiled [Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37)
runs the same original LoROM through its own APU. All eleven actual CPU
response bytes match:

`5a a5 10 99 5e 10 11 12 07 10 60`

The restricted DSP interface retains voice-0 parameters, master volume,
source directory and muted/echo-disabled flags. DSP read mirroring,
high-bit address write inhibition, muted configuration and checkpoint
restore are tested; key-on, dynamic voice processing and unmuting are
refused in this stage rather than silently generating incorrect output.

## Raw BRR decoding

The uploaded sample directory and original 36 BRR bytes are inspected
from the actual confirmed ARAM image. The snapshot reader uses the
retained DIR/SRCN registers, not a hardcoded location, to find the start
and loop addresses. It emits 16 signed samples per block, preserving
two previous 15-bit reconstructed samples and applying integer filter
coefficients, the documented reserved-range behavior and clamp-to-16-bit
then wrap-to-15-bit order. The [captured raw sample values](samples.hex)
are compared against a separate Python decoder.

An exhaustive cross product of all 16 signed-nibble values, 16 range
codes and four filters is run against 128 deterministic history
pairs, totaling 131,072 cases. The pairs include sign/overflow
boundary values and seeded arbitrary histories. Separate stream tests
verify directory indexing, 16-bit address wrap, loop continuation,
bounded truncation, end-mute termination and refusal of zero sample
budget. The actual original four-block capture from ARAM produces all
64 expected values. The waveform above is derived directly from that
capture; it is not a generated music track, a final mixed DSP waveform
or a recording of a physical console.

## Model limits

The timer stage advances during modeled SPC execution, not a verified
physical SPC stop/sleep or independent APU clock-drift implementation.
Snes9x independently confirms the settled timer and DSP parameter
results, **not** the raw decoder output or exact timer bus phases.
The BRR arithmetic and raw sample stream have their own independent
reference derived from documented integer equations. The BRR reader is
an immutable snapshot diagnostic, not a cycle-scheduled DSP voice;
Gaussian interpolation, pitch stepping, eight simultaneous voices,
envelope/ADSR, live key-on/off, noise, FIR echo, mixer clipping, audio
publication/rollback and the remaining SPC700 instruction set are
separate gates. Nothing here claims sound compatibility with arbitrary
SNES ROMs or physical timing, vendor fitting or board programming.
No third-party audio, game ROM or IPL binary is included.

References:
- [S-SMP timer register semantics](https://snes.nesdev.org/wiki/S-SMP).
- [BRR sample format](https://snes.nesdev.org/wiki/BRR_samples).
- [Fullsnes measured BRR integer equations](https://patrickjohnston.org/ASM/ROM%20data/snestek.htm), SNES APU DSP BRR Samples section.
