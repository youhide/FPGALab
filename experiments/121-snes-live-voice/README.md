# 121 · Live DSP voice and confirmed stereo PCM

The audio path now executes a bounded **live** S-DSP voice, not just
the offline raw BRR decoder. An original SPC700 program sets voice-0
parameters, the CPU reports an original controller event, and the
voice fetches its source directory and BRR data from the actual
retained ARAM. A nominal 32-APU-tick scheduler, fixed pitch $1000,
phase-zero Gaussian interpolation, direct GAIN and signed stereo
voice/master volumes produce the diagnostic pulse.

![Actual confirmed stereo pulse](evidence.svg)

The candidate PCM is staged by rollback frame. A speculative press
and a silent branch are rewound, then the pressed branch is replayed.
Only a confirmed frame may release stereo samples, exactly once.
The [actual captured PCM](confirmed.wav) is a short non-musical
diagnostic impulse sequence, not music or a commercial ROM recording.

Run `bash test.sh` for confirmation-gate and original program
verification; `bash reference-test.sh /path/to/snes9x_libretro.so`
additionally compares the actual pulse against independent Snes9x.
See [results and limits](RESULTS.md).
