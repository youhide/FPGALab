# 080 · Vendor build handoff — results

![Source preparation and remaining hardware qualification gates](evidence.svg)

## Actual pinned-source preparation

The existing 065 preparation verified all 78 pinned upstream template
files and combined them with the original lab RTL. The candidate is
the v3 core-epoch protocol, not the standalone 079 diagnostic. Two
independent new output directories produced byte-identical input
inventory manifests (96 hashed files in each). Both include the
exact Cyclone V target `5CSEBA6U23I7`, the revised QSF with multi-corner
timing analysis enabled and two compile workers, and an explicit
prepare-only evidence record.

| Check | Result |
|---|---:|
| External template hashes verified | 78 |
| Original lab source files | 18 |
| Total prepared input file hashes | 96 |
| Independent prepared candidates | 2 |
| Manifest differences | 0 |
| Existing output directory | Refused |
| Compiler/tool output during preparation | None |

The official Quartus software is still unavailable in the Linux
environment. No official full compilation was performed. The official
[17.0 Linux download](https://www.altera.com/downloads/fpga-development-tools/quartus-prime-lite-edition-design-software-version-17-0-linux)
lists the 17.0.2 update, device support and vendor login download path.
This study does not redistribute those packages or claim that a
download or installation succeeded.

## Fail-closed build evidence contract

Six offline unit tests validate the exact version filter, modified
or additional input rejection, symlink rejection, missing output
reports and the review-only qualification state. The report fixtures
are intentionally synthetic. They test the driver contract, not the
compiler, report format compatibility or timing closure.

A successful process exit must be accompanied by nonempty regular
flow, fitter and timing reports, pin-out, SOF and RBF files. Their
hashes are recorded locally. No success status is inferred from
the presence of a bitstream alone. The standard report names and
full compile path still need verification with the actual vendor tool.

The gate intentionally leaves both `hardware_qualified` and
`programming_allowed` false, including on a successful compile.

## Before board access

1. Obtain and verify the official installer and Cyclone V device files.
2. Run the full vendor flow on a fresh, local prepared candidate.
3. Inspect every timing corner, all clock/pin/I/O constraints, warnings
   and unconstrained paths. Review the HPS, PLL and CDC/reset integration.
4. Separately qualify explicit host activation and the physical acceptance
   procedure. Do not deploy the opt-in host overlay or load a device image
   merely because the source preparation passed.

No physical board was accessed. No programming image is committed.
