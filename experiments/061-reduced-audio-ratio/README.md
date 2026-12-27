# 061 · Reduced audio rate ratio

A fractional sample enable needs only the reduced rational ratio, not
the original clock-frequency integers. Divide both clock and sample
rates by their greatest common divisor at elaboration; the phase
accumulator then tracks the same sequence using fewer bits.

Run `bash test.sh` for cycle-level equivalence and the original PCM
pacing checks. Run `bash synth.sh` with Yosys's Cyclone V mapping to
compare logic resources. With the exact pinned MiSTer template,
`MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-prepared.sh`
checks the updated v2 candidate via actual simulated hps_io.
Use `python3 prepare.py /path/to/pinned/template /tmp/fpgalab-v2-audio`
to prepare only the source candidate, never to program hardware.

[Study results](RESULTS.md)
