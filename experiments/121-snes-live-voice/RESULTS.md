# 121 · Results: live one-voice stereo and frame-confirmed PCM

![Actual confirmed live DSP output, aligned pulse waveform](evidence.svg)

| Verification | Result |
|---|---:|
| Original ROM boot instruction slices | 105 |
| Original uploaded ARAM bytes | 623 |
| Physical memory checks | 131,649 |
| Modeled virtual master ticks incl. three branches | 1,707,166 |
| Nonzero speculative stereo candidates across two pressed runs | 132 |
| Nonzero candidates from silent correction | 0 |
| Nonzero confirmed stereo samples | 66, once |
| Total confirmed samples incl. earlier silent boot slices | 990 |
| Actual aligned stereo pulse vs independent oracle | 66 pairs exact |
| Actual aligned stereo pulse vs independent Snes9x | 66 pairs exact |
| Combined retained device checkpoint | 2,283 bits |

This is the first live voice in the evolving original SPC700 path.
The original program uploads its own SPC700 code and sample data, sets
the directory, source number, pitch $1000, direct gain and volume,
then waits for a CPU message. An original NMI handler samples the
controller's B button and sends a trigger. The SPC program performs
an actual DSP FLG/KON write. The voice reads the directory and BRR
data through shared retained ARAM, without a hardcoded sample address
or prerecorded audio clip.

The fixed phase-zero Gaussian tap coefficients are hardware numeric
parameters (370, 1305, 374, 0). Each signed integer step applies the
documented truncation and volume scaling. The implemented voice uses
the documented direct-GAIN envelope value, per-channel signed voice
volume and signed master volume. The BRR decoder retains filter
history, and the DSP scheduler emits a nominal sample every 32 virtual
APU ticks. The original diagnostic has leading/trailing zero blocks
around short, non-musical filter impulses; no music or external
sample data is included.

## Independent correction and verification

An early actual Snes9x comparison exposed a sign-extension error in
the Gaussian output: negative values became large positive peaks.
Explicit sign extension corrected the fixed-point path. A second
comparison with just one trailing zero block exposed the physical
reference DSP's earlier end-prefetch mute. The diagnostic uses a
second trailing zero guard block so the nonzero pulse lies outside
that unqualified end edge.

The final original LoROM runs through independently compiled official
[Snes9x 1.63 revision 921f9f7](https://github.com/snes9xgit/snes9x/tree/921f9f7b83660eb44ad263022a57a4a029057c37).
The actual eleven boot/timer/DSP response bytes remain identical
and the actual stereo output is captured by the libretro callback.
The confirmed RTL pulse is independently aligned by its first and
last nonzero stereo samples: indices 268–333 in the RTL capture
versus 23–88 in the reference callback window. The **entire 66-pair
aligned pulse is identical** in both channels, including its sign,
amplitude and integer rounding. A second independent Python oracle
decodes the original BRR bytes and computes Gaussian, direct-GAIN
and signed stereo volume arithmetic; all 66 pairs match that oracle
as well. Absolute sample-start phase, silence padding and end timing
are not equated between these different capture windows.

[Actual confirmed stereo WAV](confirmed.wav) and [raw signed-16-bit
hexadecimal stereo samples](confirmed.hex) are emitted by the actual
RTL test, not synthesized separately.

## Confirmation boundary

The voice's retained state and ARAM are part of the device/physical
journal checkpoint; the PCM history is instead a bounded external
effect buffer tagged by logical frame. It holds up to 1,024 stereo
samples per slot across eight slots. A frame is completed only on its
memory-owner end operation. Rewind or abort erases speculative slots;
only completed frames before the retained floor are emitted. The
producer waits for a reusable slot rather than overwrite undrained
confirmed samples. A dedicated test verifies erase, ordered
confirmation and a 17-cycle consumer stall.

The real controller-driven test runs a pressed speculative branch,
rewinds, runs a silent alternative (no new nonzero sample), rewinds,
and reruns the pressed branch. The complete resulting CPU, device
checkpoint and all 65,824 physical words match the first pressed run.
None of its speculative PCM reaches the external output. The
confirmed replay releases exactly 66 nonzero stereo samples once and
holds the confirmed sample stable during a deliberate consumer stall.

## Scope

The voice is **one voice, fixed pitch $1000, phase-zero Gaussian
interpolation, direct GAIN**, with echo writes disabled. Other pitch
settings, ADSR, key-on retrigger and nonzero key-off, voice mutation
during playback, multiple voices, modulation, noise, echo and
arbitrary commercial sound drivers are outside this model. The
nominal startup delay and BRR prefetch schedule do not implement
the physical DSP microcycle schedule or exact end-prefetch behavior.
The original diagnostic is guarded to avoid that known unmodeled edge.
The clock is a deterministic virtual ratio, not a physical oscillator
or clock-domain crossing proof. Exact aligned PCM for an original
diagnostic is not full SNES audio compatibility. No vendor fitting,
board programming or protected firmware/sample reproduction occurs.

Reference: [Fullsnes measured BRR/Gaussian and volume behavior](https://patrickjohnston.org/ASM/ROM%20data/snestek.htm),
[SNESdev BRR samples](https://snes.nesdev.org/wiki/BRR_samples).
