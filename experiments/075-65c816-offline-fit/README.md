# 075 · 65C816 pooled replay offline fit

A self-contained diagnostic uses the original partial 65C816 core,
pooled-memory replay and an autonomous input/correction sequence. It
drives two result LEDs in a *local fitting experiment* against the
MiSTer Cyclone V target. No FPGA programming or board access is involved.

![Autonomous rollback probe and timing iterations](evidence.svg)

The 074 byte program adapter is refined with exact prefix decoding,
a registered program-ROM response and a captured host command stage.
The original numbered study stays intact. The new stage separates
modular 32-bit address/frame arithmetic from bounded validation and
holds all admitted fields, including the confirmation floor, immutable
through completion.

```sh
bash test.sh
# Optional Yosys and nextpnr-mistral offline place-and-route:
bash route.sh /path/to/new/local-output
```

The route uses a fixed 50 MHz target and rejects an output if any timing
check or tool status fails. Its RBF is strictly a local test artifact,
not a complete MiSTer core; HPS/PLL/electrical/framework qualification
remains governed by [050](../050-offline-qualification/RESULTS.md).
Do not program the result.

[Study results](RESULTS.md)
