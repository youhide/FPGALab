<div align="center">
  <img src="assets/banner.svg" width="100%" alt="FPGALab — independent experiments in programmable hardware" />
</div>

**A hands-on laboratory for FPGA architecture, hardware/software co-design and retro computing.**

Small experiments, measurable results, and clear boundaries between simulation and physical hardware. The goal is to learn what programmable silicon can do differently, not to build another collection of console clones.

## Experiments

| # | Experiment | Focus | Status |
|---|---|---|---|
| 001 | [Frame Sync](experiments/001-frame-sync) | Deterministic simulation, checkpoints and multiplayer inputs | Linux simulation verified; hardware target planned |

<img src="experiments/001-frame-sync/architecture.svg" width="100%" alt="Frame Sync architecture: Linux Rust peer exchanges input packets with a future FPGA host. RTL and Rust are compared through canonical checkpoints." />

### 001 · Frame Sync

Can programmable hardware and a software peer execute the same game state from the same inputs, without streaming video?

The first experiment implements an original rally game twice: a SystemVerilog state machine and an independent Rust reference. Both use integer arithmetic, the same input rules, and a compact checkpoint format. A test bench compares the full state after every transition. A separate localhost demonstration exchanges input packets over UDP between two software peers.

- **10,642** cross-implementation state comparisons.
- **5** Rust unit tests, including delayed and reordered input recovery.
- **600** synchronized UDP frames on localhost, equal to a reference run.
- **128-bit** complete canonical game checkpoint.

These are Linux simulation results, not FPGA timing, network latency, or hardware compatibility claims.

## Run locally

Requirements: Rust (stable 1.85 or later), Icarus Verilog 12, Bash. No FPGA board required.

```sh
cd experiments/001-frame-sync
bash test.sh
```

The script runs formatting checks, Rust tests, the UDP demo, and the RTL comparison. It generates temporary test vectors locally; no game ROM, external service, or account is required.

## Lab principles

- Write original logic, isolate experiments, and keep platform-specific interfaces outside portable cores.
- Reproduce results in simulation before claiming physical-device support.
- Use fixed-width state, deterministic inputs and replayable fixtures.
- Keep credentials, ROMs, personal data, and machine-specific files out of the repository.
- Never advertise a device, timing target or feature as verified until it has actually been tested.

## Next experiments

- Add a raster renderer and a platform-independent frame/control interface to Frame Sync.
- Create a MiSTer target with the ARM–FPGA mailbox and prove a real hardware checkpoint round trip.
- Evaluate latency, memory bandwidth and resimulation throughput before attempting full hardware rollback.
- Investigate portable core architectures, other FPGA boards, and hybrid browser/software peers separately.

Each experiment owns its README, source, test entry point and results. New experiments live in their own numbered directory.
