# 050 · Offline qualification gate — results

![Offline evidence versus physical qualification](evidence.svg)

The lab has demonstrated its original console's synchronous timing model,
scaling, PCM pacing, real pinned hps_io RTL simulation, serialized Rust
extension transport and ARMv7-emulated host execution. The question now is
which of those results can safely be called board-ready.

## Read-only external compatibility audit

The exact 78 files from the pinned official MiSTer template and two
checksum-pinned source files from the nextpnr/Mistral backend are verified.
The framework references 14 distinct vendor-specific identifiers in its
Verilog/SystemVerilog sources. Only one of those exact names appears in
the backend's architecture identifier list: HPS MPU general-purpose.
The other 13 comprise PLL/reconfiguration and HPS boot/clock/reset/debug,
memory bridge, interrupt and peripheral blocks. See the [machine-readable
audit](framework-audit.json).

This is a source-level coverage check, not an exhaustive proof of backend
capabilities. In particular, an absent architecture identifier indicates
an unresolved mapping requirement; it is not proof that no future translation
or wrapper could implement the function. The isolated GP primitive has an
actual open-route result in 032 and 036. The backend's bitstream source still
explicitly marks configurable I/O standard/pull as TODO, so the existing
offline routed candidates are not electrically qualified.

The official complete MiSTer top is therefore **not yet a qualified target
of this open build path**. The separately prepared 045 project remains a
vendor-build candidate, not a deployable core.

## Publication consistency gate

The default source-only check verifies consecutive study directories,
README entries, complete study/result documentation, local links, result
visuals, timing acceptance rules and absence of physical FPGA images in the
public source tree. Seven negative/positive unit cases test the rejection
of nonzero exit, intermediate failed timing, falsely accepted timing,
missing/retained candidate hashes and altered pinned sources.

## Before hardware

| Gate | Status |
|---|---|
| Original console RTL and exact reference tests | Verified in Linux |
| Model timing for isolated integrated console/HPS/scanout | Verified for accepted placements only |
| Core-facing upstream hps_io logic and frame protocol | Verified in simulation |
| Rust host / GP / paced UIO / ARMv7 | Verified in native and emulated execution |
| Complete official board framework build | Blocked: official Quartus installer unavailable, open backend coverage incomplete |
| Board I/O and clock/electrical signoff | Not verified |
| Physical CDC and HPS owner/reset lifecycle | Not verified |
| Actual first-board acceptance | Not performed |

The gate never sets programming_allowed or physical_qualified true on
the basis of offline evidence. A full toolchain fit, supported I/O settings
and reviewed platform integration come before any separately authorized
device programming or physical test.
