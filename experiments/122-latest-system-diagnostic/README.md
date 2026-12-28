# 122 · Consolidated autonomous console diagnostic and MiSTer source handoff

This study consolidates the latest original CPU/APU/ARAM/DSP rollback
path into an autonomous reset-to-verdict diagnostic, with a synchronous
ROM adapter and synchronous confirmed PCM memory. It checks the
complete CPU/device replay state, scans all physical memory words
before and after replay, and accepts only the independently derived
PCM signature.

![Actual latest diagnostic PASS screen from official HPS wrapper simulation](captured-pass.png)

The complete autonomous logic maps structurally to Cyclone V using
Yosys, including block RAM and DSP multiplier primitives. The
latest source-only MiSTer project is also prepared against the exact
pinned official framework, with external memory, SD and physical audio
outputs deliberately quiet.

Run `bash test.sh` for two complete reset-to-verdict runs and a bad
independent oracle test. Run `bash synth.sh` with Yosys 0.52 to
reproduce the structural result. With the separately obtained pinned
[official Template_MiSTer](https://github.com/MiSTer-devel/Template_MiSTer/tree/d6324f239f43d3b357ddcd82326e10533e32af6e),
run `python3 build.py TEMPLATE NEW_OUTPUT` for source preparation,
or `MISTER_TEMPLATE_DIR=/path/to/template bash board-test.sh` for
the actual pinned-HPS interface regression.

[Study results and architecture evidence](RESULTS.md) ·
[Remaining prehardware and production gates](HANDOFF.md).

No vendor fit, physical board qualification, bitstream or hardware
programming is claimed or performed.
