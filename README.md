<div align="center">
  <img src="assets/banner.svg" width="100%" alt="FPGALab — independent experiments in programmable hardware" />
</div>

**A hands-on laboratory for FPGA architecture, hardware/software co-design and retro computing.**

Small experiments, measurable results, and clear boundaries between simulation and physical hardware. The goal is to learn what programmable silicon can do differently, from original cores to distributed hardware emulation.

## Experiments

| # | Experiment | Focus | Status |
|---|---|---|---|
| 001 | [Frame Sync](experiments/001-frame-sync) | Deterministic simulation, checkpoints and multiplayer inputs | Linux simulation verified · [study results](experiments/001-frame-sync/RESULTS.md) |
| 002 | [Hybrid Link](experiments/002-hybrid-link) | Live Rust/RTL lockstep over impaired UDP | Five Linux trials verified · [study results](experiments/002-hybrid-link/RESULTS.md) |
| 003 | [Rollback Engine](experiments/003-rollback-engine) | Reusable bounded RTL checkpoint/replay controller | Two core configurations simulated · [study results](experiments/003-rollback-engine/RESULTS.md) |
| 004 | [Predictive Link](experiments/004-predictive-link) | Prediction and network-triggered RTL rollback | Three fault schedules converged · [study results](experiments/004-predictive-link/RESULTS.md) |
| 005 | [Transactional Core](experiments/005-transactional-core) | Variable-latency checkpoint/step handshake | Backpressure and faults verified · [study results](experiments/005-transactional-core/RESULTS.md) |
| 006 | [Streamed Checkpoints](experiments/006-streamed-checkpoints) | Word-oriented atomic checkpoint storage | 16 KiB state and fault tests passed · [study results](experiments/006-streamed-checkpoints/RESULTS.md) |
| 007 | [Streamed Rollback](experiments/007-streamed-rollback) | Memory-backed rollback with staged restoration | Full-state equivalence verified · [study results](experiments/007-streamed-rollback/RESULTS.md) |
| 008 | [Page Undo](experiments/008-page-undo) | Incremental first-write page history | Sparse/dense traffic and rewind validated · [study results](experiments/008-page-undo/RESULTS.md) |
| 009 | [Hybrid State](experiments/009-hybrid-state) | Coordinated register checkpoints and incremental RAM undo | Complete state matched the reference · [study results](experiments/009-hybrid-state/RESULTS.md) |
| 010 | [Instruction Core](experiments/010-instruction-core) | Original CPU, shared RAM arbitration and rollback | RTL vs Rust instruction execution verified · [study results](experiments/010-instruction-core/RESULTS.md) |
| 011 | [Frame Presenter](experiments/011-frame-presenter) | Two-clock double-buffered presentation during rollback | Actual simulated rasters captured · [study results](experiments/011-frame-presenter/RESULTS.md) |
| 012 | [Confirmed Audio](experiments/012-confirmed-audio) | Speculative event replacement and once-only confirmed output | Exact event/PCM stream verified · [study results](experiments/012-confirmed-audio/RESULTS.md) |
| 013 | [Console Integration](experiments/013-console-integration) | CPU, memory rollback, confirmation, raster and audio together | Integrated local simulation verified · [study results](experiments/013-console-integration/RESULTS.md) |
| 014 | [Network Console](experiments/014-network-console) | Two live CPU consoles, input-only UDP and confirmed audiovisual output | Two Linux trials converged · [study results](experiments/014-network-console/RESULTS.md) |
| 015 | [Independent Peers](experiments/015-independent-peers) | Independently paced hosts and bounded cumulative input acknowledgments | Linux simulation converged · [study results](experiments/015-independent-peers/RESULTS.md) |
| 016 | [Synthesis Baseline](experiments/016-synthesis-baseline) | Synthesizable console, synchronous RAM and Cyclone V mapping | Both simulation and synthesis configurations passed · [study results](experiments/016-synthesis-baseline/RESULTS.md) |
| 017 | [Host Mailbox](experiments/017-host-mailbox) | Sequence-numbered, transactional host control with coherent state snapshot | Linux tests and Cyclone V mapping passed · [study results](experiments/017-host-mailbox/RESULTS.md) |
| 018 | [Rust Mailbox Driver](experiments/018-rust-mailbox-driver) | Typed commands, uncertain-request recovery and live RTL output | Four Rust tests and live console comparison passed · [study results](experiments/018-rust-mailbox-driver/RESULTS.md) |
| 019 | [Rust Netplay](experiments/019-rust-netplay) | Independent Rust UDP hosts driving two live RTL mailboxes | Simultaneous network and bus faults converged · [study results](experiments/019-rust-netplay/RESULTS.md) |
| 020 | [Outage Recovery](experiments/020-outage-recovery) | In-flight blackout, bounded stall, recovery and permanent-outage abort | Both Linux scenarios verified · [study results](experiments/020-outage-recovery/RESULTS.md) |
| 021 | [Shared Page Pool](experiments/021-shared-page-pool) | Dynamically allocated RAM before-images, bounded exhaustion and selective retirement | Linux memory soak and Cyclone V mapping verified · [study results](experiments/021-shared-page-pool/RESULTS.md) |
| 022 | [Bounded Console Pool](experiments/022-bounded-console-pool) | Full CPU console with workload-bounded history pool and confirmed retirement | Linux netplay and Cyclone V mappings passed · [study results](experiments/022-bounded-console-pool/RESULTS.md) |
| 023 | [Board Self-Test](experiments/023-board-selftest) | Autonomous Rally rollback verification ROM and first-board gate | Linux self-test and Cyclone V mapping passed · [study results](experiments/023-board-selftest/RESULTS.md) |
| 024 | [Board Status Video](experiments/024-board-status-video) | Self-test verdict, counters and full checkpoint rendered directly in RTL | Exact Linux video and Cyclone V mapping passed · [study results](experiments/024-board-status-video/RESULTS.md) |
| 025 | [MiSTer Evaluation Adapter](experiments/025-mister-adapter) | Original emu interface, pinned template verification and separate local build staging | Linux interface simulation verified · Quartus and board gate pending · [study results](experiments/025-mister-adapter/RESULTS.md) |
| 026 | [Session Agreement](experiments/026-session-agreement) | Compatibility handshake and stale input epoch isolation | Three compatible software UDP trials converged; incompatible session refused · [study results](experiments/026-session-agreement/RESULTS.md) |
| 027 | [Open Cyclone V Flow](experiments/027-open-cyclonev) | Source-built nextpnr/Mistral, routing and RBF generation for the exact target | Two offline probes routed, timing model passed; no physical test · [study results](experiments/027-open-cyclonev/RESULTS.md) |
| 028 | [Open Raster Probe](experiments/028-open-raster-probe) | Registered telemetry boundary, full raster logic and timing acceptance | Registered placement passed; three direct placements rejected · [study results](experiments/028-open-raster-probe/RESULTS.md) |
| 029 | [Autonomous Console Self-Test](experiments/029-console-selftest) | Integrated CPU, rollback, RAM and confirmed output without host | Exact Linux checks passed; open-flow 50 MHz attempt rejected · [study results](experiments/029-console-selftest/RESULTS.md) |
| 030 | [Multi-stage Instruction Core](experiments/030-pipelined-cpu) | Transactional fetch, decode, execution and register commit | Linux CPU/console/netplay verified; improved but rejected timing · [study results](experiments/030-pipelined-cpu/RESULTS.md) |
| 031 | [Registered Command Boundary](experiments/031-registered-command) | Captured command fields and stable transaction handshakes | Linux checks passed; best 48.33 MHz, three rejected placements · [study results](experiments/031-registered-command/RESULTS.md) |
| 032 | [HPS GP Probe](experiments/032-hps-gp-probe) | Isolated 32-bit HPS primitive, toggle/ack protocol | 384 simulated transactions; open-flow routed · no physical test · [study results](experiments/032-hps-gp-probe/RESULTS.md) |
| 033 | [Staged Restore Validation](experiments/033-staged-restore) | Private response capture, wordwise validation and fail-closed publication | Exact Linux checks passed; timing regressed to 38.29 MHz · [study results](experiments/033-staged-restore/RESULTS.md) |
| 034 | [Timing-driven Routing](experiments/034-timing-driven-route) | Controlled timing-driven router settings on the exact 031 netlist | Two offline placements passed 50 MHz; best 55.56 MHz · [study results](experiments/034-timing-driven-route/RESULTS.md) |
| 035 | [GP Mailbox Transport](experiments/035-gp-mailbox) | 32-bit split transactions and real RTL mailbox over GP segments | Unit and two-host UDP verification passed · [study results](experiments/035-gp-mailbox/RESULTS.md) |
| 036 | [Integrated HPS Console Probe](experiments/036-hps-console-probe) | Hard HPS GP primitive, GP transport and actual mailbox console | 52.37 MHz offline model, exact repeat; no physical test · [study results](experiments/036-hps-console-probe/RESULTS.md) |
| 037 | [Rust GP Port Driver](experiments/037-rust-gp-driver) | Board-neutral raw GP codec and fail-closed session recovery | Seven Rust unit tests and actual RTL mailbox verified · [study results](experiments/037-rust-gp-driver/RESULTS.md) |
| 038 | [Rust GP Netplay](experiments/038-rust-gp-netplay) | Two Rust-owned GP codecs over live UDP and simulated consoles | 12 exact checkpoints under three fault surfaces · [study results](experiments/038-rust-gp-netplay/RESULTS.md) |
| 039 | [ARMv7 Linux Execution](experiments/039-armv7-linux) | Official ARM cross-target build and QEMU Cortex-A9 execution | Seven ARM tests plus single/dual RTL host verification passed · [study results](experiments/039-armv7-linux/RESULTS.md) |
| 040 | [GP Outage Recovery](experiments/040-gp-outage-recovery) | Complete blackouts through native and ARM GP netplay stacks | Temporary recovery and bounded permanent-loss abort verified · [study results](experiments/040-gp-outage-recovery/RESULTS.md) |
| 041 | [Shared-clock Scanout](experiments/041-shared-clock-scanout) | 4× registered block-RAM scanout | 614,400 exact pixels; 86.28 MHz offline route · [study results](experiments/041-shared-clock-scanout/RESULTS.md) |
| 042 | [HPS Scaled Console](experiments/042-hps-scaled-console) | Integrated HPS mailbox and single-clock scanout | 54.26 MHz model, byte-identical repeat · [study results](experiments/042-hps-scaled-console/RESULTS.md) |
| 043 | [MiSTer Extension Framing](experiments/043-mister-extension) | Core-specific framed EXT_BUS commands | 256 publications and duplicate suppression verified · [study results](experiments/043-mister-extension/RESULTS.md) |
| 044 | [Fractional PCM Pacing](experiments/044-audio-pacer) | Single-clock 48 kHz nominal sample enable | 1,000,000 exact clock checks · [study results](experiments/044-audio-pacer/RESULTS.md) |
| 045 | [MiSTer Core-facing Adapter](experiments/045-mister-core-adapter) | Pinned emu header and actual hps_io, video and paced audio | Four wrapper simulations passed; full framework fitting pending · [study results](experiments/045-mister-core-adapter/RESULTS.md) |
| 046 | [Rust MiSTer Extension Port](experiments/046-rust-mister-port) | Host codec implementing exact 16-bit extension frames | Five Rust checks and actual hps_io command path passed · [study results](experiments/046-rust-mister-port/RESULTS.md) |
| 047 | [Adaptive Mailbox Polling](experiments/047-paced-mailbox) | Bounded busy-status waiting | 95.8% fewer UIO frames; exact state · [study results](experiments/047-paced-mailbox/RESULTS.md) |
| 048 | [Serialized UIO Session](experiments/048-serialized-uio) | Exclusive begin/word/end with fail-closed cleanup | 2,236 sessions released, exact state · [study results](experiments/048-serialized-uio/RESULTS.md) |
| 049 | [ARMv7 MiSTer Host](experiments/049-arm-mister-host) | Cross-built paced and serialized host under Cortex-A9 | 13 ARM tests and two actual hps_io integrations passed · [study results](experiments/049-arm-mister-host/RESULTS.md) |
| 050 | [Offline Qualification Gate](experiments/050-offline-qualification) | Evidence consistency and pinned framework coverage audit | 13 vendor identifiers not exposed; hardware unqualified · [study results](experiments/050-offline-qualification/RESULTS.md) |
| 051 | [Authenticated Session](experiments/051-authenticated-session) | HMAC-SHA256 input admission and epoch binding | 8 tests, 480 loopback UDP datagrams · [study results](experiments/051-authenticated-session/RESULTS.md) |
| 052 | [Authenticated Console Netplay](experiments/052-authenticated-console) | Live RTL peers, authenticated frames and hostile outage traffic | 28 exact checkpoints; bounded idle abort · [study results](experiments/052-authenticated-console/RESULTS.md) |
| 053 | [Session Bootstrap](experiments/053-session-bootstrap) | OS random material, bounded retries and readiness | 5 tests; loss recovery and wrong-key timeout · [study results](experiments/053-session-bootstrap/RESULTS.md) |
| 054 | [Bootstrap and Authenticated Console](experiments/054-bootstrap-console) | Lossy session startup and authenticated live RTL netplay on x86/ARM | 55 exact checkpoints; native and ARM runs passed · [study results](experiments/054-bootstrap-console/RESULTS.md) |
| 055 | [Progress-based Session Liveness](experiments/055-progress-liveness) | Authentic current-epoch replay cannot substitute for new progress | Legacy failure reproduced; 28 exact checkpoints with correction · [study results](experiments/055-progress-liveness/RESULTS.md) |
| 056 | [Reset-fenced MiSTer Extension](experiments/056-reset-fenced-extension) | Suppress interrupted host frames across reset | 96 active-frame resets; 768 stale words ignored · [study results](experiments/056-reset-fenced-extension/RESULTS.md) |
| 057 | [Versioned Transaction Trailer](experiments/057-transaction-trailer) | Explicit markers and staged commit at trailer | 192 resets, 10 host tests, exact command checkpoint · [study results](experiments/057-transaction-trailer/RESULTS.md) |
| 058 | [Owner-observed Reset Epoch](experiments/058-owner-epoch) | Invalidate receipts across owner-observed reset events | 8 interrupted ports poisoned, 1,280 releases · [study results](experiments/058-owner-epoch/RESULTS.md) |
| 059 | [Version 2 Network Console](experiments/059-v2-network-console) | Authenticated live netplay through actual hps_io and paced v2 owner | 28 exact checkpoints, 94.9% fewer UIO sessions in representative normal run · [study results](experiments/059-v2-network-console/RESULTS.md) |
| 060 | [Version 2 Fit Probe](experiments/060-v2-fit-probe) | Diagnostic raw HPS and v2 console in open flow | 50.95 MHz final offline model; 12,903 staged ACKs · [study results](experiments/060-v2-fit-probe/RESULTS.md) |
| 061 | [Reduced Audio Rate Ratio](experiments/061-reduced-audio-ratio) | GCD-reduced fractional PCM phase | 5,000,015 checks, 40% fewer isolated mapped ALUTs · [study results](experiments/061-reduced-audio-ratio/RESULTS.md) |
| 062 | [Local Bus-owner IPC](experiments/062-owner-ipc) | Bounded Rust/C++ local IPC and single owner transaction execution | 94 actual hps_io sessions released; reset/timeout checks · [study results](experiments/062-owner-ipc/RESULTS.md) |
| 063 | [Bounded Owner-word Handshake](experiments/063-bounded-owner-word) | Deadline-bounded ACK callback and fail-closed IPC | Two upstream unbounded loops found; stuck ACK isolated in 8 reads · [study results](experiments/063-bounded-owner-word/RESULTS.md) |
| 064 | [Supervised Private Guest](experiments/064-supervised-guest) | Explicit owner-spawned worker and private inherited socketpair | 4 lifecycle guests reaped; 94 actual RTL sessions released · [study results](experiments/064-supervised-guest/RESULTS.md) |
| 065 | [Core-local Reset Epoch](experiments/065-core-epoch) | V3 explicit arming; soft reset revokes old guest | 64 resets, 166 actual hps_io releases · [study results](experiments/065-core-epoch/RESULTS.md) |
| 066 | [Version 3 Private Owner](experiments/066-v3-private-owner) | Supervised v3 guest, unreported soft reset and explicit restart | 200 sessions released, two fresh exact STEPs · [study results](experiments/066-v3-private-owner/RESULTS.md) |
| 067 | [Platform Lifecycle Composition](experiments/067-platform-lifecycle) | Recognized-core activation, bounded word and supervised guest | 7/7 acquisitions/releases; five pinned integration sources audited · [study results](experiments/067-platform-lifecycle/RESULTS.md) |
| 068 | [Portable Trusted Guest Launcher](experiments/068-portable-guest-launcher) | Standard POSIX spawn, C99 descriptor sanitizer | Native strict build and v3 RTL lifecycle; 100 sessions released · [study results](experiments/068-portable-guest-launcher/RESULTS.md) |
| 069 | [ARM Platform Owner Compatibility](experiments/069-arm-platform-owner) | Official GCC 10.2.1 and ARMv7 owner/launcher/guest | Legacy incompatibility reproduced; 100 RTL sessions released · [study results](experiments/069-arm-platform-owner/RESULTS.md) |
| 070 | [Main MiSTer Source Overlay](experiments/070-main-owner-overlay) | Pinned full application cross-link | Clean default/opt-in ARM builds; no automatic activation · [study results](experiments/070-main-owner-overlay/RESULTS.md) |
| 071 | [Quiescent Owner Admission](experiments/071-quiescent-owner) | Busy-port exclusion and reap-only supervisor | 15 masks refused; 100 deferred polls; ARM link · [study results](experiments/071-quiescent-owner/RESULTS.md) |
| 072 | [Platform Port Exclusion](experiments/072-platform-port-exclusion) | Shared legacy/owner gate | 20,000 native + 60,000 ARM owner transactions; no intermediate state · [study results](experiments/072-platform-port-exclusion/RESULTS.md) |
| 073 | [65C816 Instruction Foundation](experiments/073-65c816-instruction-foundation) | Original partial 65C816 ISA and checkpoint | 25,600 executions; 54,688 byte transactions; Cyclone V mapping · [study results](experiments/073-65c816-instruction-foundation/RESULTS.md) |
| 074 | [65C816 Pooled Memory Replay](experiments/074-65c816-pooled-replay) | CPU checkpoints and bounded RAM before-images | 128 input corrections; 131,072 RAM comparisons; fault containment · [study results](experiments/074-65c816-pooled-replay/RESULTS.md) |
| 075 | [65C816 Offline Fit](experiments/075-65c816-offline-fit) | Autonomous rollback probe and command pipeline | 52.16 MHz modeled signoff; byte-identical repeated RBF; offline only · [study results](experiments/075-65c816-offline-fit/RESULTS.md) |
| 076 | [65C816 Stack and Subroutines](experiments/076-65c816-stack-calls) | Native banked calls and width-dependent stack | 44,000 executions; exact nested return; prior rollback unchanged · [study results](experiments/076-65c816-stack-calls/RESULTS.md) |
| 077 | [65C816 Stack Rollback](experiments/077-65c816-stack-rollback) | Nested calls and input-dependent stack before-images | 32 divergent groups repaired; 7,488 journal writes; 131,072 exact RAM words · [study results](experiments/077-65c816-stack-rollback/RESULTS.md) |
| 078 | [65C816 Arithmetic](experiments/078-65c816-arithmetic) | Binary subtraction, comparisons, flags and remaining short branches | 318,144 executions; zero differential mismatch · [study results](experiments/078-65c816-arithmetic/RESULTS.md) |
| 079 | [65C816 Stack Arithmetic Fit](experiments/079-65c816-stack-arithmetic-fit) | Integrated banked subtraction, compare, branch and rollback diagnostic | 64.55 MHz modeled at 50 MHz; 32 divergent groups repaired · [study results](experiments/079-65c816-stack-arithmetic-fit/RESULTS.md) |
| 080 | [Vendor Build Handoff](experiments/080-vendor-build-handoff) | Reproducible multicorner preparation of the full pinned MiSTer v3 candidate | Two identical 96-file manifests; official compile still pending · [study results](experiments/080-vendor-build-handoff/RESULTS.md) |
| 081 | [65C816 Interrupt Boundaries](experiments/081-65c816-interrupts) | BRK, COP, RTI and explicit boundary IRQ/NMI | 350,144 executions; zero differential mismatch · [study results](experiments/081-65c816-interrupts/RESULTS.md) |
| 082 | [65C816 Interrupt Rollback](experiments/082-65c816-interrupt-rollback) | Pending IRQ/NMI checkpointed with CPU and RAM | 128 corrections; 131,072 matching RAM words · [study results](experiments/082-65c816-interrupt-rollback/RESULTS.md) |
| 083 | [65C816 Interrupt Fit](experiments/083-65c816-interrupt-fit) | Autonomous interrupt and pending-event rollback diagnostic | 56.21 MHz modeled at 50 MHz; 73 commands per run · [study results](experiments/083-65c816-interrupt-fit/RESULTS.md) |
| 084 | [65C816 Register Transfers and Addressing](experiments/084-65c816-addressing) | Direct pages and width-aware indexed addressing | 100 opcode paths; 438,208 executions · [study results](experiments/084-65c816-addressing/RESULTS.md) |
| 085 | [65C816 Indirect Addressing](experiments/085-65c816-indirect) | Direct and stack-relative 16/24-bit pointer paths | 114 opcode paths; 466,880 executions · [study results](experiments/085-65c816-indirect/RESULTS.md) |
| 086 | [65C816 Mutable-Pointer Rollback](experiments/086-65c816-pointer-rollback) | Real indirect writes with corrected target addresses and IRQ/NMI | 128 corrections; 131,072 matching RAM words · [study results](experiments/086-65c816-pointer-rollback/RESULTS.md) |
| 087 | [65C816 Mutable-Pointer Fit](experiments/087-65c816-pointer-fit) | Autonomous replay with changed memory targets | 57.93 MHz modeled at 50 MHz; 74 commands per run · [study results](experiments/087-65c816-pointer-fit/RESULTS.md) |
| 088 | [65C816 Memory ALU Matrix](experiments/088-65c816-memory-alu) | Shared addressing for six accumulator ALU families | 198 opcode paths; 638,912 executions · [study results](experiments/088-65c816-memory-alu/RESULTS.md) |
| 089 | [65C816 Read-Modify-Write](experiments/089-65c816-rmw) | Shared memory modifications and width-aware comparisons | 238 opcode paths; 720,832 executions · [study results](experiments/089-65c816-rmw/RESULTS.md) |
| 090 | [65C816 Memory ALU Netplay](experiments/090-65c816-memory-netplay) | Independent live RTL consoles, real memory ALU and RMW over UDP | 81 measured network corrections; 131,072 matching RAM words · [study results](experiments/090-65c816-memory-netplay/RESULTS.md) |
| 091 | [65C816 Memory ALU RMW Fit](experiments/091-65c816-rmw-fit) | Autonomous real memory counter readback across rollback | 53.93 MHz modeled at 50 MHz; 74 commands per run · [study results](experiments/091-65c816-rmw-fit/RESULTS.md) |
| 092 | [65C816 Stack and Control Transfers](experiments/092-65c816-stack-control) | Extended stack and indirect control flow | 251 opcode paths; 747,456 executions · [study results](experiments/092-65c816-stack-control/RESULTS.md) |
| 093 | [65C816 Decoder and Scheduler Boundaries](experiments/093-65c816-scheduler) | All byte-value decoder paths; retained wait/stop and interruptible block move | 256 decoder values; 757,696 executions · [study results](experiments/093-65c816-scheduler/RESULTS.md) |
| 094 | [65C816 Packed-decimal Arithmetic](experiments/094-65c816-decimal) | Shared decimal ADC/SBC, complete byte operand/carry space and independent corpus | 1,937,344 local and 80,000 external executions; zero mismatches · [study results](experiments/094-65c816-decimal/RESULTS.md) |
| 095 | [65C816 Control Addresses](experiments/095-65c816-control-addressing) | Emulation JSL/RTL, program-bank pointers and correct indexed JSR access order | 98,304 local and 200,000 external executions; zero mismatches · [study results](experiments/095-65c816-control-addressing/RESULTS.md) |
| 096 | [65C816 Data-address Boundaries](experiments/096-65c816-data-addressing) | Bank-zero and linear 24-bit data progression; pointer wrapping | 131,072 local and 240,000 external/refusal runs; zero unexpected mismatches · [study results](experiments/096-65c816-data-addressing/RESULTS.md) |
| 097 | [65C816 Block-move Widths](experiments/097-65c816-block-widths) | Emulation and 8-bit-index block moves; extended PLB | 800 complete external transfers; 402,522 byte boundaries · [study results](experiments/097-65c816-block-widths/RESULTS.md) |
| 098 | [65C816 Decimal Lookahead and Fit](experiments/098-65c816-decimal-fit) | Autonomous decimal address calculation, carry lookahead and exact Cyclone V routing | 54.32 MHz final model; byte-identical repeat; no board test · [study results](experiments/098-65c816-decimal-fit/RESULTS.md) |
| 099 | [MiSTer 65C816 Diagnostic](experiments/099-mister-65c816-diagnostic) | Latest CPU autonomous rollback, official board-facing source handoff and real HPS menu/reset/raster | 89 vendor inputs; 614,400 exact pixels; vendor fitting pending · [study results](experiments/099-mister-65c816-diagnostic/RESULTS.md) |
| 100 | [SNES CPU Memory Aperture](experiments/100-snes-memory-aperture) | Full 24-bit CPU map, WRAM mirrors, WMDATA and original reset-vector CPU program | All 16,777,216 addresses and full replay matched · [study results](experiments/100-snes-memory-aperture/RESULTS.md) |
| 101 | [SNES CPU I/O](experiments/101-snes-cpu-io) | Boundary NMI/IRQ, manual two-pad serial state, unified MDR and coordinated restoration | CPU interrupt handlers and full WRAM replay verified · [study results](experiments/101-snes-cpu-io/RESULTS.md) |
| 102 | [SNES PPU Memory Ports](experiments/102-snes-ppu-ports) | CPU-written VRAM/CGRAM, address remap, planar tile samples | 262,144 remap checks and full VRAM/CGRAM replay, captured RTL pixels · [study results](experiments/102-snes-ppu-ports/RESULTS.md) |
| 103 | [Canonical SNES Memory Owner](experiments/103-snes-memory-owner) | Shared journal of physical WRAM, VRAM and CGRAM byte lanes | 246,400 physical-word comparisons, exact RTL rewind/replay · [study results](experiments/103-snes-memory-owner/RESULTS.md) |
| 104 | [Bounded SNES Instruction Slices](experiments/104-snes-slice-scheduler) | Automatic CPU/device/memory correction, input context and bounded history admission | Actual changed input replay and atomic capacity abort verified · [study results](experiments/104-snes-slice-scheduler/RESULTS.md) |
| 105 | [Confirmed SNES Tilemap](experiments/105-snes-confirmed-tiles) | CPU-written journaled tilemap, confirmed-memory inspection and atomic pixel publication | 3,072 exact RGB555 comparisons, actual captured image · [study results](experiments/105-snes-confirmed-tiles/RESULTS.md) |
| 106 | [SNES Master Time and External Bus](experiments/106-snes-master-time) | Nominal NTSC noninterlaced geometry, MEMSEL and virtual byte-access pacing | 714,732 tick geometry checks and exact paced CPU replay · [study results](experiments/106-snes-master-time/RESULTS.md) |
| 107 | [SNES General DMA Ownership](experiments/107-snes-general-dma) | Bounded eight-channel A-to-B DMA, all transfer patterns and exclusive CPU bus ownership | Real CPU-configured DMA into journaled VRAM/CGRAM with exact replay · [study results](experiments/107-snes-general-dma/RESULTS.md) |
| 108 | [Unified Timed SNES DMA System](experiments/108-snes-timed-dma-system) | Shared CPU/DMA virtual master time, atomic checkpoint and bounded admission | Exact timed correction and 29-page pressure abort · [study results](experiments/108-snes-timed-dma-system/RESULTS.md) |
| 109 | [Autonomous Timed SNES Diagnostic](experiments/109-snes-autonomous-diagnostic) | Original ROM, autonomous whole-memory rollback and Cyclone V structural synthesis | Two exact 197,120-word diagnostics, bad-oracle refusal and mapped resource counts · [study results](experiments/109-snes-autonomous-diagnostic/RESULTS.md) |
| 110 | [Gem Runner](experiments/110-gem-runner) | Original playable CPU/DMA/PPU controller demo with nominal VBlank fields and corrected input replay | Interactive Linux RTL play, 49,152 exact captured pixels · [study results](experiments/110-gem-runner/RESULTS.md) |
| 111 | [Independent Gem Runner Reference](experiments/111-gem-runner-reference) | Actual BG1 register setup and original LoROM run in upstream Snes9x | Five identical RTL/reference PNGs, 81,920 pixel comparisons · [study results](experiments/111-gem-runner-reference/RESULTS.md) |
| 112 | [SNES PPU Readback and Reverse DMA](experiments/112-snes-readback-dma) | Retained VRAM prefetch/CGRAM read state and journaled B-to-A DMA | Exact RTL/Snes9x 34-byte readback and full physical replay · [study results](experiments/112-snes-readback-dma/RESULTS.md) |
| 113 | [SNES CPU Arithmetic MMIO](experiments/113-snes-cpu-math) | Iterative retained multiply/divide registers, zero divisor and nominal delay | 98,304 arithmetic cases, direct Snes9x result equality and full replay · [study results](experiments/113-snes-cpu-math/RESULTS.md) |
| 114 | [SNES Automatic Joypad](experiments/114-snes-autojoy) | Timed retained dual-pad automatic read at VBlank, busy polling and integrated replay | 16 exact independent Snes9x bytes, 98,572 memory checks · [study results](experiments/114-snes-autojoy/RESULTS.md) |
| 115 | [SNES Object Memory and Sprites](experiments/115-snes-objects) | Native OAM ports, bounded DMA, confirmed 4bpp sprite rendering and journal replay | 16,384 exact RGB555 pixels and 10 readback bytes vs Snes9x · [study results](experiments/115-snes-objects/RESULTS.md) |
| 116 | [SNES Mode 0/1 Layer Composition](experiments/116-snes-layer-composition) | 2bpp and 4bpp BG1 + OBJ, scroll and full restricted priority ladder | 32,768 exact independently rendered crop pixels, 12 nonempty priority cases per mode · [study results](experiments/116-snes-layer-composition/RESULTS.md) |
| 117 | [SNES Mode 1 Full Frame](experiments/117-snes-mode1-full-frame) | Three background layers, BG3 priority, 8/16px tiles, multi-screen maps and per-line OBJ cache | 114,688 exact full-frame pixels vs independent Snes9x, conservative sprite budgets · [study results](experiments/117-snes-mode1-full-frame/RESULTS.md) |
| 118 | [SNES HDMA Scanline Scroll](experiments/118-snes-hdma) | Eight retained direct/indirect channels, exclusive timed bus and actual per-line BG scroll | 448 replayed lines; 57,344 exact full-frame pixels and six exact Snes9x register bytes · [study results](experiments/118-snes-hdma/RESULTS.md) |
| 119 | [SNES APU Bootstrap and SPC700](experiments/119-snes-apu-bootstrap) | Clean-room upload, original SPC700 execution, fractional APU clock and atomic 64 KiB ARAM | 304 uploaded bytes, five exact Snes9x responses, 263,299 word checks and unchanged full-frame HDMA regression · [study results](experiments/119-snes-apu-bootstrap/RESULTS.md) |
| 120 | [SNES SPC Timers and BRR](experiments/120-snes-timers-brr) | Retained three-timer and restricted DSP registers; original BRR directory/sample data and raw integer decode | 131,072 arithmetic cases, 64 exact raw samples and 11 exact Snes9x response bytes · [study results](experiments/120-snes-timers-brr/RESULTS.md) |
| 121 | [SNES Live DSP and Confirmed PCM](experiments/121-snes-live-voice) | Live original diagnostic voice, retained ARAM fetch, fixed Gaussian/direct gain and frame-tagged confirmed stereo | 66 exact aligned stereo samples vs Snes9x; speculative and silent branches rewound without leaks · [study results](experiments/121-snes-live-voice/RESULTS.md) |
| 122 | [Latest System Diagnostic and MiSTer Handoff](experiments/122-latest-system-diagnostic) | Autonomous latest CPU, memory, PPU, HDMA, SPC and confirmed PCM with strict official-template source preparation | Independent PCM oracle, 307,200 board-wrapper pixels and structural Cyclone V mapping; physical fitting pending · [study results](experiments/122-latest-system-diagnostic/RESULTS.md) |

<img src="experiments/001-frame-sync/architecture.svg" width="100%" alt="Frame Sync architecture: Linux Rust peer exchanges input packets with a future FPGA host. RTL and Rust are compared through canonical checkpoints." />

### 001 · Frame Sync

Can programmable hardware and a software peer execute the same game state from the same inputs, without streaming video?

The first experiment implements an original rally game twice: a SystemVerilog state machine and an independent Rust reference. Both use integer arithmetic, the same input rules, and a compact checkpoint format. A test bench compares the full state after every transition. A separate localhost demonstration exchanges input packets over UDP between two software peers.

- **10,642** cross-implementation state comparisons.
- **5** Rust unit tests, including delayed and reordered input recovery.
- **600** synchronized UDP frames on localhost, equal to a reference run.
- **128-bit** complete canonical game checkpoint.

These are Linux simulation results, not FPGA timing, network latency, or hardware compatibility claims.

### 002 · Hybrid Link

<img src="experiments/002-hybrid-link/architecture.svg" width="100%" alt="Rust and an RTL simulator communicate through a fault-injecting UDP relay" />

The software model and a live RTL simulator now exchange real input datagrams. Five consecutive trials completed 1,200 frames in total, despite 505 intentionally dropped datagrams and 464 out-of-order deliveries. Every checkpoint matched. Read the [methodology and measurements](experiments/002-hybrid-link/RESULTS.md).

### 003 · Rollback Engine

<img src="experiments/003-rollback-engine/architecture.svg" width="100%" alt="A reusable RTL controller restores past checkpoints, replays inputs and publishes the corrected state" />

A separate RTL controller now handles corrections and replay, independently of the attached game/state machine. 4,201 Rally commands and a second 64-bit core configuration passed in simulation. The maximum 32-frame replay takes 67 simulated clock edges with the experiment’s single-cycle core. [Read the study](experiments/003-rollback-engine/RESULTS.md).

### 004 · Predictive Link

<img src="experiments/004-predictive-link/architecture.svg" width="100%" alt="Predictive Rust and RTL peers converge after delayed UDP inputs" />

The live RTL rollback controller now corrects wrong predictions triggered by received datagrams. Across three controlled fault schedules, 1,080 speculative frames and 697 RTL corrections converged at all 18 confirmation barriers. [Read the study](experiments/004-predictive-link/RESULTS.md).

### 005 · Transactional Core Interface

<img src="experiments/005-transactional-core/architecture.svg" width="100%" alt="Rollback controller exchanges held request and acknowledged response with a variable-latency core" />

A transactional core interface now decouples replay from the time a core needs to step or restore. All 22,446 accepted operations received a response and the 4,201-command reference trace still matched. Invalid responses quarantine the controller without publishing a bad state. [Read the study](experiments/005-transactional-core/RESULTS.md).

### 006 · Streamed Checkpoints

<img src="experiments/006-streamed-checkpoints/architecture.svg" width="100%" alt="Four committed memory banks and one reusable staging bank" />

A 32-bit word stream stores 16 KiB checkpoints with one staging bank shared by four logical slots. The previous published snapshots survived partial and final-word write faults or cancellation. 262,736 output bytes matched their deterministic patterns. [Read the study](experiments/006-streamed-checkpoints/RESULTS.md).

### 007 · Streamed Rollback

<img src="experiments/007-streamed-rollback/architecture.svg" width="100%" alt="Rollback scheduler coordinates a mutable word-array core and shared-staging-bank checkpoint store" />

The rollback scheduler now saves and restores a core with 16 KiB of actual mutable simulation state over the narrow stream. 86,016 full-state word comparisons matched the independent oracle; partially imported states were never committed in the fault trials. [Read the study](experiments/007-streamed-rollback/RESULTS.md).

### 008 · Page Undo

<img src="experiments/008-page-undo/architecture.svg" width="100%" alt="Only before-images of modified pages are copied into the undo log" />

An incremental before-image log copies only the first version of each modified page per frame. The synthetic sparse workload reduced copied checkpoint payload by 98.65% (608 words instead of 45,056); the dense trial retained the full-copy payload, and all 90,112 live-memory word comparisons passed. [Read the study](experiments/008-page-undo/RESULTS.md).

### 009 · Hybrid State

<img src="experiments/009-hybrid-state/architecture.svg" width="100%" alt="A rollback coordinator restores both full register checkpoints and incremental RAM before-images" />

A coordinator now restores complete register checkpoints together with incremental memory history. All 61 full-register comparisons and 249,856 RAM word comparisons matched an independent oracle after mixed-depth input corrections. [Read the study](experiments/009-hybrid-state/RESULTS.md).

### 010 · Instruction Core

<img src="experiments/010-instruction-core/architecture.svg" width="100%" alt="An original instruction core and rollback controller share an arbitrated RAM port" />

An original experimental CPU now executes a real instruction program with loads, intercepted stores, branches and frame yields. The independent Rust interpreter and RTL agree across 75 command vectors and 307,200 RAM words. [Read the study](experiments/010-instruction-core/RESULTS.md).

### 011 · Frame Presenter

<img src="experiments/011-frame-presenter/after.png" width="320" alt="Actual simulated raster of corrected logical frame 34" />

A two-clock double-buffered presenter rendered the corrected Rally state without exposing an aborted image or mixing front/back-bank pixels. All 115,200 active output pixels matched the geometric oracle. [See the actual raster captures and study](experiments/011-frame-presenter/RESULTS.md).

### 012 · Confirmed Audio

<img src="experiments/012-confirmed-audio/waveform.svg" width="100%" alt="Actual waveform of the seven confirmed non-musical test pulses" />

A bounded event gate separates reversible audio predictions from irreversible playback. Seven confirmed test pulses produced 896 exact PCM samples; stale, changed and unconfirmed events never reached the sink. [Listen to the short captured test signal and read the study](experiments/012-confirmed-audio/RESULTS.md).

### 013 · Console Integration

<img src="experiments/013-console-integration/console.png" width="320" alt="Confirmed CPU-driven diagnostic raster captured from RTL" />

The CPU, hybrid rollback, incremental RAM, confirmation policy, raster presenter and audio event path now work together in a scripted local session. RAM, registers, 96,000 actual pixels and 1,664 PCM samples matched the independent reference. [View captured evidence](experiments/013-console-integration/RESULTS.md).

### 014 · Network Console

<img src="experiments/014-network-console/confirmed.png" width="320" alt="Final confirmed raster captured from a network-driven RTL console" />

Two live instances of the integrated console now exchange inputs through impaired UDP loopback. Across two seeded runs, 74 hardware corrections led to 24 exact checkpoints, 98,304 RAM words, 460,800 display pixels and 17,152 PCM samples matching the independent reference. [Read the network study](experiments/014-network-console/RESULTS.md).

### 015 · Independent Peers

<img src="experiments/015-independent-peers/trace.svg" width="100%" alt="Wall-clock trace showing independently confirmed local checkpoints" />

The console hosts now step independently instead of sharing logical network rounds. Each maintains a bounded four-frame input and rollback window with cumulative receipt acknowledgments. Both live simulations converged through loss and jitter, matching all 16 register checkpoints, 65,536 RAM words, 307,200 pixels and 12,032 PCM samples. [Read the study](experiments/015-independent-peers/RESULTS.md).

### 016 · Synthesis Baseline

<img src="experiments/016-synthesis-baseline/resources.svg" width="100%" alt="Measured Cyclone V primitive mapping for dual and shared clock console configurations" />

The integrated console now uses a synthesizable boot-initialized RAM and portable top. Both clock configurations passed simulation and Cyclone V-family technology mapping; choosing a shared display clock reduced mapped general ALUT cells by 76.2% while moving raster storage to block RAM. [Read the synthesis study](experiments/016-synthesis-baseline/RESULTS.md).

### 017 · Host Mailbox

<img src="experiments/017-host-mailbox/architecture.svg" width="100%" alt="Sequence-numbered host mailbox and coherent snapshot" />

A 32-bit transaction interface now controls the integrated console through staged, retry-safe commands. The complete test exercised 2,419 bus transactions and 60 duplicate doorbells without a second execution, preserving exact rollback and confirmed output. [Read the mailbox study](experiments/017-host-mailbox/RESULTS.md).

### 018 · Rust Mailbox Driver

<img src="experiments/018-rust-mailbox-driver/retries.svg" width="100%" alt="Measured transport retry counts from the live Rust-to-RTL session" />

The Rust host now controls the real simulated mailbox using a transport-independent driver. In 24 logical frames, 78 command sequences completed despite 296 intentionally withheld or skipped transactions, with exact memory, raster and confirmed PCM output. [Read the driver study](experiments/018-rust-mailbox-driver/RESULTS.md).

### 019 · Rust Netplay

<img src="experiments/019-rust-netplay/trace.svg" width="100%" alt="Measured local capture times of two independent Rust netplay hosts" />

The network endpoint, transactional Rust driver and synthesizable console now form an end-to-end Linux simulation. One observed run recovered from 288 dropped UDP datagrams and 449 mailbox retries; all 12 canonical checkpoints and exact raster/PCM outputs matched the independent interpreter. [Read the netplay study](experiments/019-rust-netplay/RESULTS.md).

### 020 · Outage Recovery

<img src="experiments/020-outage-recovery/trace.svg" width="100%" alt="Measured checkpoint progression during a 1.5-second complete UDP blackout" />

The end-to-end Rust/RTL stack now survives a complete in-flight network blackout by stalling instead of overflowing the rollback window. Both peers recovered after communication returned; the permanent-outage scenario explicitly aborted without claiming completion. [Read the outage study](experiments/020-outage-recovery/RESULTS.md).

### 021 · Shared Page Pool

<img src="experiments/021-shared-page-pool/resources.svg" width="100%" alt="Fixed and shared pool reserved RAM and Cyclone V block RAM comparison" />

A shared 32-page undo pool reduces reserved history from 64 KiB to 4 KiB in the tested configuration. Capacity pressure is explicit: unlogged writes are refused before mutation, an open frame can be aborted, and confirmed history can be selectively released. The separate memory study verified 876,544 exact words and mapped 21 versus 80 M10K primitives in standalone controller/RAM configurations. [Read the memory pool study](experiments/021-shared-page-pool/RESULTS.md).

### 022 · Bounded Console Pool

<img src="experiments/022-bounded-console-pool/resources.svg" width="100%" alt="Measured full-console M10K primitive reduction with a bounded page pool" />

For the original one-store-per-frame CPU, an enforced write bound and confirmed-floor retirement reduce reserved undo history from 64 KiB to 512 bytes. Both the integrated reference and live Rust netplay passed; the console and mailbox mappings use 57 M10K primitives instead of 120. [Read the bounded-console study](experiments/022-bounded-console-pool/RESULTS.md).

### 023 · Board Self-Test

<img src="experiments/023-board-selftest/evidence.svg" width="100%" alt="Observed autonomous self-test counts, final checkpoint and negative controls" />

A synthesizable autonomous test now issues 196 Rally rollback commands from an independent Rust oracle ROM, including 24 exact checkpoint restores and 12 expected rejections. Sticky verdicts, a watchdog and reset/re-run passed in simulation. [Read the study and first-board gate](experiments/023-board-selftest/RESULTS.md).

### 024 · Board Status Video

<img src="experiments/024-board-status-video/pass.png" width="480" alt="Actual passing diagnostic display rendered by the simulated RTL" />

The autonomous test can now show its own verdict and exact checkpoint values on a board-neutral 640×480 raster. Both passing and deliberately failed outputs were captured from RTL and verified through independent character decoding. [View the two actual captures](experiments/024-board-status-video/RESULTS.md).

### 025 · MiSTer Evaluation Adapter

<img src="experiments/025-mister-adapter/architecture.svg" width="100%" alt="Original lab evaluation adapter and separately pinned MiSTer template preparation" />

An original board-facing adapter and preparation script now create a separate evaluation project from 78 verified upstream template files. Both default and optional port configurations passed simulation against the actual pinned header using a stub HPS interface. [Read the evaluation study](experiments/025-mister-adapter/RESULTS.md). Quartus compile, fitting and the first physical test are still pending.

### 026 · Session Agreement

<img src="experiments/026-session-agreement/architecture.svg" width="100%" alt="Session agreement before an input packet reaches the rollback window" />

A compatibility gate compares the exact manifest and binds the two attempt nonces to every input envelope. Three software UDP trials delivered 576 peer-frames and 280 corrections to the same final Rally state; an incompatible core identity opened no session. [Read the session study](experiments/026-session-agreement/RESULTS.md). This is not an authenticated transport.

### 027 · Open Cyclone V Flow

<img src="experiments/027-open-cyclonev/evidence.svg" width="100%" alt="Open synthesis and place-and-route pipeline and measured experimental clock model" />

The Linux source-built experimental nextpnr/Mistral backend routed a 16-bit counter and the original autonomous rollback tester for the exact MiSTer Cyclone V device. Both output RBFs were byte-identical across two invocations at seed 1, and the timing model passed 50 MHz. [Read the open flow study](experiments/027-open-cyclonev/RESULTS.md). Neither file has been loaded onto hardware; the full MiSTer framework is not verified by this study.

### 028 · Open Raster Probe

<img src="experiments/028-open-raster-probe/evidence.svg" width="100%" alt="Registered diagnostic telemetry and four experimental timing results" />

A one-clock telemetry boundary preserved the raster observation behavior and passed the experimental 50 MHz target after three direct variants were rejected. The registered placement reported 53.76 MHz. [Read the raster routing study](experiments/028-open-raster-probe/RESULTS.md). This remains an offline probe, not a qualified display or MiSTer bitstream.

### 029 · Autonomous Console Self-Test

<img src="experiments/029-console-selftest/evidence.svg" width="100%" alt="Exact console simulation results and the rejected routing timing model" />

The integrated CPU console executes 25 commands autonomously, confirms its final frame and checks its output digests. Two Linux runs matched every reference RAM word, pixel and PCM sample; injected failure and timeout were detected. The first open-flow placement failed the 50 MHz target, establishing a concrete CPU timing bottleneck. [Read the console study](experiments/029-console-selftest/RESULTS.md).

### 030 · Multi-stage Instruction Core

<img src="experiments/030-pipelined-cpu/evidence.svg" width="100%" alt="Multi-stage CPU and improved but rejected timing model" />

Independent CPU, integrated console and live UDP comparisons retain identical architectural state and confirmed output. The final open-flow timing model improves from 41.06 to 45.23 MHz, still below the 50 MHz target. [Read the CPU study](experiments/030-pipelined-cpu/RESULTS.md).

### 031 · Registered Command Boundary

<img src="experiments/031-registered-command/evidence.svg" width="100%" alt="Registered command decode and three timing-model attempts" />

The autonomous sequencer captures commands before ISSUE. Fifty command captures and 20,192 stable ISSUE/WAIT cycles preserved the exact output. The best final timing-model result is 48.33 MHz; all three placements were rejected. [Read the command study](experiments/031-registered-command/RESULTS.md).

### 032 · HPS GP Probe

<img src="experiments/032-hps-gp-probe/evidence.svg" width="100%" alt="Original echo protocol and isolated HPS general-purpose primitive" />

The experimental open flow routed the isolated Cyclone V HPS general-purpose primitive, and the original request/acknowledgment echo passed 384 simulated transactions. [Read the HPS study](experiments/032-hps-gp-probe/RESULTS.md). This does not qualify asynchronous physical timing or access real HPS registers.

### 033 · Staged Restore Validation

<img src="experiments/033-staged-restore/evidence.svg" width="100%" alt="Staged restore response validation and measured timing regression" />

The private response and per-word validation pipeline retained exact CPU/memory/netplay results and rejected every malformed restore word. Unfortunately the measured 50 MHz placement regressed to 38.29 MHz. [Read the staged restore study](experiments/033-staged-restore/RESULTS.md). The 031 architecture remains the best measured integrated timing candidate.

### 034 · Timing-driven Routing

<img src="experiments/034-timing-driven-route/evidence.svg" width="100%" alt="Five routing settings and seed comparisons with two passing candidates" />

With the original integrated 031 design unchanged, timing-driven rip-up yielded two accepted 50 MHz offline routing results. The best final model is 55.56 MHz. [Read the timing study](experiments/034-timing-driven-route/RESULTS.md). Neither file is a physically qualified bitstream.

### 035 · GP Mailbox Transport

<img src="experiments/035-gp-mailbox/evidence.svg" width="100%" alt="GP segmentation and exact real mailbox exchange in simulated console netplay" />

The segmented GP transport carries full 32-bit reads/writes to the real RTL mailbox. Two existing Rust UDP hosts drove the simulated console through more than ten thousand acknowledged segments and verified exact state, memory, audio and video. [Read the transport study](experiments/035-gp-mailbox/RESULTS.md). Real HPS access and physical CDC remain unqualified.

### 036 · Integrated HPS Console Probe

<img src="experiments/036-hps-console-probe/evidence.svg" width="100%" alt="Integrated HPS primitive and console routing comparison" />

The strong seed-3 configuration from 034 routed the complete mailbox console with the HPS GP primitive at 52.37 MHz final model; the candidate reproduced exactly. The behavioral wrapper also matched a confirmed raster and PCM sequence. [Read the HPS console study](experiments/036-hps-console-probe/RESULTS.md).

### 037 · Rust GP Port Driver

<img src="experiments/037-rust-gp-driver/evidence.svg" width="100%" alt="Rust GP codec real simulated integration and seven unit tests" />

A Rust implementation of the GP codec owns the raw toggle/acknowledgment transaction and integrates with the original mailbox bus trait. The live RTL console processed 1,060 acknowledged segments with 225 injected uncertain receipts recovered. [Read the Rust driver study](experiments/037-rust-gp-driver/RESULTS.md).

### 038 · Rust GP Netplay

<img src="experiments/038-rust-gp-netplay/evidence.svg" width="100%" alt="Two actual Rust GP peers and three simultaneous simulated fault surfaces" />

Two independent Rust-owned GP codecs drove live RTL consoles over the existing UDP scheduler; packet loss, mailbox retry and GP receipt uncertainty were injected together. Twelve exact state and output checkpoints converged. [Read the end-to-end netplay study](experiments/038-rust-gp-netplay/RESULTS.md).

### 039 · ARMv7 Linux Execution

<img src="experiments/039-armv7-linux/evidence.svg" width="100%" alt="ARMv7 hard-float cross-compiled hosts running in QEMU Cortex-A9" />

Official Rust ARMv7 targets compiled the codec and network harness, and static ARM executables ran in QEMU Cortex-A9 user-mode emulation. Seven ARM tests, a single-console driver and a complete two-peer scenario passed. [Read the ARM study](experiments/039-armv7-linux/RESULTS.md). Native host RTL simulation remains separate from physical ARM/HPS access.

### 040 · GP Outage Recovery

<img src="experiments/040-gp-outage-recovery/evidence.svg" width="100%" alt="Complete network blackout recovery and bounded termination" />

Native Linux and emulated Cortex-A9 Rust GP peers recovered after complete temporary network loss and terminated on persistent loss without advancing beyond the configured speculation bounds. [Read the outage study](experiments/040-gp-outage-recovery/RESULTS.md).

### 041 · Shared-clock Scanout

<img src="experiments/041-shared-clock-scanout/evidence.svg" width="100%" alt="Shared-clock Scanout measured evidence" />

The registered-read scanout reduces the mapped memory from 9,600 MLABs to 40 M10K blocks and produces a nominal 640×480 raster in a single clock. Exact scaling and sync passed; the standalone timing model reached 86.28 MHz. [Read the study](experiments/041-shared-clock-scanout/RESULTS.md).

### 042 · HPS Scaled Console

<img src="experiments/042-hps-scaled-console/confirmed.svg" width="100%" alt="HPS Scaled Console measured evidence" />

The real HPS mailbox console uses the shared-clock scanout with the same 57 M10K blocks. Its 54.26 MHz accepted placement reproduced byte-for-byte. [Read the study](experiments/042-hps-scaled-console/RESULTS.md).

### 043 · MiSTer Extension Framing

<img src="experiments/043-mister-extension/evidence.svg" width="100%" alt="MiSTer Extension Framing measured evidence" />

The original core-specific 16-bit extension protocol claims only its own prefix, stages GP publications and rejects partial/conflicting sequences. Standard and file transactions remain unclaimed. [Read the study](experiments/043-mister-extension/RESULTS.md).

### 044 · Fractional PCM Pacing

<img src="experiments/044-audio-pacer/evidence.svg" width="100%" alt="Fractional PCM Pacing measured evidence" />

An exact fractional sample enable produces nominal 48 kHz from 50 MHz without a generated clock, consuming confirmed PCM or explicit silence. [Read the study](experiments/044-audio-pacer/RESULTS.md).

### 045 · MiSTer Core-facing Adapter

<img src="experiments/045-mister-core-adapter/evidence.svg" width="100%" alt="MiSTer Core-facing Adapter measured evidence" />

The original console is prepared against the pinned official MiSTer template and verifies the real upstream hps_io RTL in default and optional configurations. Complete vendor fitting remains pending. [Read the study](experiments/045-mister-core-adapter/RESULTS.md).

### 046 · Rust MiSTer Extension Port

<img src="experiments/046-rust-mister-port/evidence.svg" width="100%" alt="Rust MiSTer Extension Port measured evidence" />

The Rust codec drives the actual pinned hps_io extension through raw 16-bit words and recovers uncertain receipts, preserving the existing mailbox driver. [Read the study](experiments/046-rust-mister-port/RESULTS.md).

### 047 · Adaptive Mailbox Polling

<img src="experiments/047-paced-mailbox/evidence.svg" width="100%" alt="Adaptive Mailbox Polling measured evidence" />

Growing busy-status waits from 2 to 128 µs reduced the measured UIO traffic from 55,113 to 2,296 frames without changing writes or corrected state. [Read the study](experiments/047-paced-mailbox/RESULTS.md).

### 048 · Serialized UIO Session

<img src="experiments/048-serialized-uio/evidence.svg" width="100%" alt="Serialized UIO Session measured evidence" />

Every acquired extension session is released even on transfer error; a failed release or ambiguous ownership poisons the transport. [Read the study](experiments/048-serialized-uio/RESULTS.md).

### 049 · ARMv7 MiSTer Host

<img src="experiments/049-arm-mister-host/evidence.svg" width="100%" alt="ARMv7 MiSTer Host measured evidence" />

Both the paced and serialized host implementations execute as ARMv7 machine code under Cortex-A9 emulation and reproduce native command results. [Read the study](experiments/049-arm-mister-host/RESULTS.md).

### 050 · Offline Qualification Gate

<img src="experiments/050-offline-qualification/evidence.svg" width="100%" alt="Offline Qualification Gate measured evidence" />

The pinned framework and open backend coverage audit distinguishes offline modeled results from physical readiness. Thirteen vendor identifiers and electrical settings remain unqualified; programming is not authorized. [Read the study](experiments/050-offline-qualification/RESULTS.md).

### 051 · Authenticated Session

<img src="experiments/051-authenticated-session/evidence.svg" width="100%" alt="Authenticated input admission measured evidence" />

The Rust network boundary rejects corrupted, reflected or stale-epoch
envelopes before input admission. The loopback fixture confirmed 96 frames
and rejected 288 malformed datagrams. [Read the study](experiments/051-authenticated-session/RESULTS.md).

### 052 · Authenticated Console Netplay

<img src="experiments/052-authenticated-console/evidence.svg" width="100%" alt="Authenticated netplay under malicious and stale packet injection" />

Two live RTL cores recover from a 1.5-second outage and abort a permanent
outage at the idle deadline even while forged or stale datagrams arrive.
[Read the study](experiments/052-authenticated-console/RESULTS.md).

### 053 · Session Bootstrap

<img src="experiments/053-session-bootstrap/evidence.svg" width="100%" alt="Bounded session bootstrap measurements" />

Operating-system random secrets and nonces, paced retries, explicit peer
readiness and a five-second opening deadline. Loopback loss and asymmetric
proof loss are tested. [Read the study](experiments/053-session-bootstrap/RESULTS.md).

### 054 · Bootstrap and Authenticated Console

<img src="experiments/054-bootstrap-console/evidence.svg" width="100%" alt="Native and ARM bootstrap and netplay measured evidence" />

Both native and Cortex-A9-emulated Rust hosts establish authenticated
sessions through loss, then run the same independent live RTL gameplay
checks. [Read the study](experiments/054-bootstrap-console/RESULTS.md).

### 055 · Progress-based Session Liveness

<img src="experiments/055-progress-liveness/evidence.svg" width="100%" alt="Old and corrected idle policy under authenticated replay" />

The prior activity-based timeout failed under authentic replay. A separate
progress policy requires a newly admitted input or an advancing
acknowledgment. Recovery and bounded terminal abort work despite replay.
[Read the study](experiments/055-progress-liveness/RESULTS.md).

### 056 · Reset-fenced MiSTer Extension

<img src="experiments/056-reset-fenced-extension/evidence.svg" width="100%" alt="Reset fence and active-frame reset results" />

The previous decoder could claim a stale command prefix while host
select remained asserted across reset. The revised bridge waits for
startup and an observed idle boundary. [Read the study](experiments/056-reset-fenced-extension/RESULTS.md).

### 057 · Versioned Transaction Trailer

<img src="experiments/057-transaction-trailer/evidence.svg" width="100%" alt="Version 2 framed transaction verification" />

A zero-filled unclaimed response could masquerade as success in the old
codec. Version 2 requires operation and completion markers, and publishes
writes only after an accepted trailer. [Read the study](experiments/057-transaction-trailer/RESULTS.md).

### 058 · Owner-observed Reset Epoch

<img src="experiments/058-owner-epoch/evidence.svg" width="100%" alt="Owner reset generation guard and cleanup evidence" />

The exclusive owner supplies a reset generation; stale receipts poison
the old transport, deselection is mandatory, and a fresh driver begins
at sequence zero. Native and ARM hosts passed against actual simulated
hps_io RTL. [Read the study](experiments/058-owner-epoch/RESULTS.md).

### 059 · Version 2 Network Console

<img src="experiments/059-v2-network-console/evidence.svg" width="100%" alt="Integrated v2 network console measurements" />

Two independent live RTL consoles now use the version-2 hps_io path,
owner epoch guard, authenticated UDP and progress liveness together.
Adaptive polling lowered observed UIO traffic by 94.9% in a normal
representative run; recovery and bounded terminal abort also passed.
[Read the study](experiments/059-v2-network-console/RESULTS.md).

### 060 · Version 2 Fit Probe

<img src="experiments/060-v2-fit-probe/evidence.svg" width="100%" alt="Offline fit and functional probe for the version 2 console" />

A diagnostic raw HPS topology with the v2 console passed all modeled
50 MHz stages; final margin was only 1.9%. This is not a fitted official
MiSTer framework. [Read the study](experiments/060-v2-fit-probe/RESULTS.md).

### 061 · Reduced Audio Rate Ratio

<img src="experiments/061-reduced-audio-ratio/evidence.svg" width="100%" alt="Exact rational PCM pacing and mapped resource reduction" />

The reduced ratio preserves every tested sample decision while
shrinking the phase accumulator from 26 to 12 bits and mapped ALUTs
from 90 to 54. [Read the study](experiments/061-reduced-audio-ratio/RESULTS.md).

### 062 · Local Bus-owner IPC

<img src="experiments/062-owner-ipc/evidence.svg" width="100%" alt="Local bus owner IPC verification" />

The Rust guest issues bounded transactions through a C++ serialized
owner on a local Unix stream. The fixture executed a real sequence-zero
STEP through the actual pinned hps_io RTL and released all sessions.
[Read the study](experiments/062-owner-ipc/RESULTS.md).

### 063 · Bounded Owner-word Handshake

<img src="experiments/063-bounded-owner-word/evidence.svg" width="100%" alt="Bounded owner word handshake under stuck ACK and reset" />

The existing upstream word helper has two unbounded ACK waits.
The callback model uses finite budgets and rejects an uncertain
transaction without retaining the selected bus. [Read the study](experiments/063-bounded-owner-word/RESULTS.md).

### 064 · Supervised Private Guest

<img src="experiments/064-supervised-guest/evidence.svg" width="100%" alt="Private owner-launched guest lifecycle and RTL verification" />

The C++ owner explicitly starts one Rust worker with a private inherited
endpoint, not a listening service. Lifecycle changes close and reap the
guest; a fresh generation is required before explicit restart.
[Read the study](experiments/064-supervised-guest/RESULTS.md).

### 065 · Core-local Reset Epoch

<img src="experiments/065-core-epoch/evidence.svg" width="100%" alt="V3 core-local generation validation" />

The v3 extension revokes authorization on soft reset even when the
previous guest is not notified. A new host explicitly arms the fresh
generation; the normal four-word data exchange remains unchanged.
[Read the study](experiments/065-core-epoch/RESULTS.md).

### 066 · Version 3 Private Owner

<img src="experiments/066-v3-private-owner/evidence.svg" width="100%" alt="Version 3 private owner and reset recovery evidence" />

The supervised private v3 guest is rejected when a core reset goes
unreported to the owner. Only explicit advancement of the owner
generation permits a fresh launch; both behavioral and actual hps_io
tests passed. [Read the study](experiments/066-v3-private-owner/RESULTS.md).

### 067 · Platform Lifecycle Composition

<img src="experiments/067-platform-lifecycle/evidence.svg" width="100%" alt="Platform lifecycle composition and pinned source audit" />

An explicitly recognized v3 core, persistent bounded word backend
and supervised private guest are composed under one fault lifecycle.
The source audit identifies real upstream integration boundaries
without modifying the external project.
[Read the study](experiments/067-platform-lifecycle/RESULTS.md).

### 068 · Portable Trusted Guest Launcher

<img src="experiments/068-portable-guest-launcher/evidence.svg" width="100%" alt="Portable trusted launcher and private descriptor cleanup" />

A small trusted C99 launcher sanitizes the inherited descriptor table
before executing the explicit Rust guest, removing the dependency on
a recent GNU libc spawn extension. The v3 RTL lifecycle passed.
[Read the study](experiments/068-portable-guest-launcher/RESULTS.md).

### 069 · ARM Platform Owner Compatibility

<img src="experiments/069-arm-platform-owner/evidence.svg" width="100%" alt="Official Arm toolchain and QEMU owner/guest verification" />

The exact GCC 10.2.1 baseline rejects the legacy GNU spawn extension.
The portable launcher and composed owner now cross-build and execute
as ARM machine code; the v3 Rust guest also passed the actual hps_io
RTL path under QEMU. [Read the study](experiments/069-arm-platform-owner/RESULTS.md).

### 070 · Main MiSTer Source Overlay

<img src="experiments/070-main-owner-overlay/evidence.svg" width="100%" alt="Pinned Main MiSTer application cross-link evidence" />

The original application and opt-in source overlay cross-link with the
official ARM compiler. Native failure fixtures check the lifecycle fence;
activation is deliberately not wired. [Read the study](experiments/070-main-owner-overlay/RESULTS.md).

### 071 · Quiescent Owner Admission

<img src="experiments/071-quiescent-owner/evidence.svg" width="100%" alt="Quiescent owner and reap-only supervision evidence" />

The owner refuses occupied select/strobe combinations and defers
guest I/O while supervising child termination independently. The
cross-linked candidate remains inactive. [Read the study](experiments/071-quiescent-owner/RESULTS.md).

### 072 · Platform Port Exclusion

<img src="experiments/072-platform-port-exclusion/evidence.svg" width="100%" alt="Pinned platform port exclusion and contention tests" />

The identified legacy port accessors and the opt-in owner share an
exclusion gate. Concurrent fixtures observe no intermediate state;
the actual pinned application cross-links but remains inactive.
[Read the study](experiments/072-platform-port-exclusion/RESULTS.md).

### 073 · 65C816 Instruction Foundation

<img src="experiments/073-65c816-instruction-foundation/evidence.svg" width="100%" alt="Original 65C816 instruction subset and checkpoint evidence" />

An original partial implementation of the real 65C816 instruction architecture
matches an independent Rust model for 25,600 executions, then replays
an authored banked-memory program. No commercial console or ROM
compatibility is claimed. [Read the study](experiments/073-65c816-instruction-foundation/RESULTS.md).

### 074 · 65C816 Pooled Memory Replay

<img src="experiments/074-65c816-pooled-replay/evidence.svg" width="100%" alt="65C816 register checkpoint and pooled RAM replay" />

The partial 65C816 core now uses the existing incremental history
engine to automatically correct inputs, recover CPU and memory state,
and quarantine partial failure. [Read the study](experiments/074-65c816-pooled-replay/RESULTS.md).

### 075 · 65C816 Offline Fit

<img src="experiments/075-65c816-offline-fit/evidence.svg" width="100%" alt="Autonomous 65C816 probe and modeled timing iterations" />

The isolated diagnostic fits the exact Cyclone V target after registering
the ROM response and capturing the admission fields. The fixed-seed
repeat produces identical bytes; no physical qualification is claimed.
[Read the study](experiments/075-65c816-offline-fit/RESULTS.md).

### 076 · 65C816 Stack and Subroutines

<img src="experiments/076-65c816-stack-calls/evidence.svg" width="100%" alt="Nested stack frames and banked return verification" />

The original CPU now has near and native long subroutine calls and
width-aware register stack operations. The independent instruction
fixture and prior pooled replay/autonomous simulations pass.
[Read the study](experiments/076-65c816-stack-calls/RESULTS.md).

### 077 · 65C816 Stack Rollback

<img src="experiments/077-65c816-stack-rollback/evidence.svg" width="100%" alt="Nested banked stack writes and two-page rollback agreement" />

The banked-call fixture now uses the existing pooled undo architecture
for real stack writes. Both the stack and counter word diverge before
late input correction; complete RAM and CPU state agree after replay.
[Read the study](experiments/077-65c816-stack-rollback/RESULTS.md).

### 078 · 65C816 Arithmetic

<img src="experiments/078-65c816-arithmetic/evidence.svg" width="100%" alt="Exhaustive binary subtraction and mixed instruction verification" />

Twelve additional opcode encoding paths, all 131,072 binary 8-bit SBC input/carry
combinations, mixed-width conditional control flow and two bus-wait schedules.
The existing nested-call rollback integration also passes with the expanded CPU.

[Read the study](experiments/078-65c816-arithmetic/RESULTS.md).

### 079 · 65C816 Stack Arithmetic Fit

<img src="experiments/079-65c816-stack-arithmetic-fit/evidence.svg" width="100%" alt="Integrated stack and arithmetic rollback diagnostic and modeled Cyclone V route" />

Subtraction, compare and banked control flow inside the journaled console;
two-peer exact replay and autonomous readback pass. The isolated
open-backend placement meets the 50 MHz model at 64.55 MHz.

[Read the study](experiments/079-65c816-stack-arithmetic-fit/RESULTS.md).

### 080 · Vendor Build Handoff

<img src="experiments/080-vendor-build-handoff/evidence.svg" width="100%" alt="Verified full vendor source preparation versus still-closed hardware gate" />

Pinned v3 project, multi-corner timing configuration and a conservative
local compile/evidence runner. Two preparations yield identical manifests;
the actual official compiler remains a prerequisite.

[Read the study](experiments/080-vendor-build-handoff/RESULTS.md).

### 081 · 65C816 Interrupt Boundaries

<img src="experiments/081-65c816-interrupts/evidence.svg" width="100%" alt="Interrupt entry, stack and return with deterministic boundary tests" />

Native and emulation interrupt stack handling, explicit hardware event
acceptance, nested returns and the prior rollback compatibility test.
The host owns and checkpoints external pending events.

[Read the study](experiments/081-65c816-interrupts/RESULTS.md).

### 082 · 65C816 Interrupt Rollback

<img src="experiments/082-65c816-interrupt-rollback/evidence.svg" width="100%" alt="Checkpointed interrupt events restored with CPU and journaled RAM" />

Pending IRQ/NMI bits are now part of the integrated system checkpoint.
Two-peer replay repairs divergent pending events and actual stack writes,
with full RAM agreement and fault quarantine.

[Read the study](experiments/082-65c816-interrupt-rollback/RESULTS.md).

### 083 · 65C816 Interrupt Fit

<img src="experiments/083-65c816-interrupt-fit/evidence.svg" width="100%" alt="Autonomous interrupt rollback diagnostic and Cyclone V modeled frequency" />

The integrated event-aware console passes an autonomous checkpoint
oracle across two reset runs. The isolated open-backend placement and
route meets the 50 MHz model at 56.21 MHz.

[Read the study](experiments/083-65c816-interrupt-fit/RESULTS.md).

### 084 · 65C816 Register Transfers and Addressing

<img src="experiments/084-65c816-addressing/evidence.svg" width="100%" alt="Direct-page wrapping, 24-bit bank carry and differential instruction evidence" />

The original CPU reaches 100 opcode encoding paths, including
width-aware register transfers and direct/indexed data access.
The independent reference, actual-memory programs and prior integrated
interrupt rollback all pass.

[Read the study](experiments/084-65c816-addressing/RESULTS.md).

### 085 · 65C816 Indirect Addressing

<img src="experiments/085-65c816-indirect/evidence.svg" width="100%" alt="Short pointer page wrapping, long pointer page crossing and differential verification" />

The original CPU adds 14 load/store paths for short and long pointers
and stack-relative addressing. Native/emulation actual-memory replay
and the prior integrated interrupt rollback regression pass.

[Read the study](experiments/085-65c816-indirect/RESULTS.md).

### 086 · 65C816 Mutable-Pointer Rollback

<img src="experiments/086-65c816-pointer-rollback/evidence.svg" width="100%" alt="Real indirect store address changes during rollback, with full RAM comparison" />

Late remote input changes an actual RAM pointer and the address of
a journaled write. Replay restores both candidate targets, memory
and interrupt state; a corrupted pointer cannot escape the write gate.

[Read the study](experiments/086-65c816-pointer-rollback/RESULTS.md).

### 087 · 65C816 Mutable-Pointer Fit

<img src="experiments/087-65c816-pointer-fit/evidence.svg" width="100%" alt="Autonomous mutable pointer replay and isolated modeled Cyclone V timing" />

The autonomous diagnostic verifies both real memory targets after
corrected inputs. The isolated open flow closes at 57.93 MHz in
its timing model.

[Read the study](experiments/087-65c816-pointer-fit/RESULTS.md).

### 088 · 65C816 Memory ALU Matrix

<img src="experiments/088-65c816-memory-alu/evidence.svg" width="100%" alt="Shared addressing matrix for six ALU families, opcode coverage and differential results" />

The decoder shares the existing addressing path across six memory ALU
families. It adds 84 opcode paths with just 67 additional ALUTs in
structural mapping; original RAM programs and rollback regression pass.

[Read the study](experiments/088-65c816-memory-alu/RESULTS.md).

### 089 · 65C816 Read-Modify-Write

<img src="experiments/089-65c816-rmw/evidence.svg" width="100%" alt="Width-aware read-modify-write verification and opcode coverage" />

The CPU shares its existing address path for shifts, rotates, memory
modifications and comparisons. Actual memory tests check high/low
writeback order and restore fencing through instruction retirement.

[Read the study](experiments/089-65c816-rmw/RESULTS.md).

### 090 · 65C816 Memory ALU Netplay

<img src="experiments/090-65c816-memory-netplay/evidence.svg" width="100%" alt="Two independent live RTL CPU consoles over a locally impaired UDP relay" />

The expanded CPU runs actual memory ALU and RMW instructions in
two independently paced consoles. Late inputs delivered through
UDP change the pointer, memory and interrupts; both peers converge
against a separate oracle despite losses, duplicates and reordering.

[Read the study](experiments/090-65c816-memory-netplay/RESULTS.md).

### 091 · 65C816 Memory ALU RMW Fit

<img src="experiments/091-65c816-rmw-fit/evidence.svg" width="100%" alt="Autonomous RMW counter readback with isolated modeled Cyclone V timing" />

The updated console returns the actual RMW frame counter in Y,
so the autonomous oracle checks it after every correction. The
isolated route meets the 50 MHz target at 53.93 MHz.

[Read the study](experiments/091-65c816-rmw-fit/RESULTS.md).

### 092 · 65C816 Stack and Control Transfers

<img src="experiments/092-65c816-stack-control/evidence.svg" width="100%" alt="Extended stack address policy and indirect control-flow verification" />

The original CPU now reaches 251 encoding paths, including the
extended emulation stack behavior and indirect control. A hardware
interrupt following an extended push retains its own wrap policy.

[Read the study](experiments/092-65c816-stack-control/RESULTS.md).

### 093 · 65C816 Decoder and Scheduler Boundaries

<img src="experiments/093-65c816-scheduler/evidence.svg" width="100%" alt="All 256 decoder values with restricted semantics, interruptible block move and retained wait/stop" />

The decoder now has a path for every opcode value. Native block
moves can resume from a byte boundary; WAI/STP are included in the
CPU and composite checkpoints. The instruction-level model still
has explicit semantic and timing limits.

[Read the study](experiments/093-65c816-scheduler/RESULTS.md).

### 094 · 65C816 Packed-decimal Arithmetic

<img src="experiments/094-65c816-decimal/evidence.svg" width="100%" alt="Packed-decimal digit correction with local exhaustive and external corpus measurements" />

Native and emulation ADC/SBC support decimal and binary arithmetic in the shared instruction path, including invalid decimal digits. A pinned external corpus independently checks 40,000 immediate-mode architectural states. The local suite exercises every 8-bit operand pair and carry for both operations and modes.

[Read the study](experiments/094-65c816-decimal/RESULTS.md).

### 095 · 65C816 Control Addresses

<img src="experiments/095-65c816-control-addressing/evidence.svg" width="100%" alt="Indexed JSR stack-before-pointer ordering and external corpus results" />

Emulation long call/return and program-bank indexed pointer wrap are verified. Real mutable RAM tests observe stack writes aliasing the high instruction operand and target pointer. Ten independent data files verify complete state and meaningful byte transactions.

[Read the study](experiments/095-65c816-control-addressing/RESULTS.md).

### 096 · 65C816 Data-address Boundaries

<img src="experiments/096-65c816-data-addressing/evidence.svg" width="100%" alt="Bank-zero versus 24-bit data progression with explicitly refused reference disagreement" />

Data words and pointer bytes cross their appropriate bank boundaries. One documented conflict in unaligned emulation indirect-X pointer behavior remains fail-closed rather than being mislabeled as conformance.

[Read the study](experiments/096-65c816-data-addressing/RESULTS.md).

### 097 · 65C816 Block-move Widths

<img src="experiments/097-65c816-block-widths/evidence.svg" width="100%" alt="Native and emulation move width and complete external block-transfer evidence" />

The full-width count and selected-width indices now work independently in native and emulation modes. External whole-transfer fixtures verify each consecutive byte boundary and the completed checkpoint; the emulation PLB edge also passes independent data.

[Read the study](experiments/097-65c816-block-widths/RESULTS.md).

### 098 · 65C816 Decimal Lookahead and Fit

<img src="experiments/098-65c816-decimal-fit/evidence.svg" width="100%" alt="Serial decimal route rejection and optimized lookahead acceptance measured against 50 MHz" />

The autonomous rollback fixture runs actual decimal arithmetic during every forward/replayed frame. The first route fails at 42.89 MHz; parallel digit carry lookahead passes at 54.32 MHz with the unchanged target, all differential tests and a byte-identical independent repeat.

[Read the study](experiments/098-65c816-decimal-fit/RESULTS.md).

### 099 · MiSTer 65C816 Diagnostic

<img src="experiments/099-mister-65c816-diagnostic/captured-pass.png" width="85%" alt="Actual simulated autonomous 65C816 PASS screen from prepared MiSTer source project" />

The latest 65C816 rollback diagnostic now has a distinct board-facing evaluation project using the pinned official MiSTer template. Actual HPS menu responses, reset, inactive external interfaces and the complete diagnostic raster pass simulation. A hash-checked official Quartus handoff is ready; complete fitting and physical qualification remain pending.

[Read the study](experiments/099-mister-65c816-diagnostic/RESULTS.md).

## Original playable RTL demo

<img src="experiments/110-gem-runner/collected.png" width="55%" alt="Actual confirmed RTL Gem Runner image after collecting a gem" />

[Gem Runner](experiments/110-gem-runner) boots an original LoROM-style program through CPU, DMA and PPU memory ports, updates from controller input in nominal VBlank and renders confirmed 128×128 RTL tilemap images. Run turn-by-turn with `python3 play.py` from its study directory. The [independent reference study](experiments/111-gem-runner-reference) runs the same updated ROM in upstream Snes9x and the RTL; five actual game crops are byte-identical. It is an original diagnostic game on the modeled subset, not full SNES hardware compatibility.

## Run locally

Requirements: Rust (stable 1.85 or later), Icarus Verilog 12, Bash, Python 3. No FPGA board required.

```sh
bash test.sh
```

The scripts run formatting checks, Rust tests, the UDP demo, the RTL comparison, the hybrid network experiment, and the RTL rollback experiment, predictive networking, variable-latency replay, streamed checkpoint storage, memory-backed rollback, incremental page undo, hybrid register/memory replay, instruction-core execution, raster presentation, confirmed audio output, integrated console verification, input-only networking between two live console simulations, independently paced peers with cumulative acknowledgments, synchronous memory integration, transactional host mailbox operation, Rust-to-mailbox retry recovery, independent Rust UDP hosts using live mailboxes, complete-outage recovery/termination, shared-page pool memory tests, bounded-pool console netplay, an autonomous rollback self-test, diagnostic video verification, MiSTer evaluation interface simulation, session agreement/epoch isolation, the open-flow probe wrapper simulation, raster observation with registered telemetry, autonomous console verification, multi-stage CPU integration, registered command stability, an isolated GP-port protocol, staged checkpoint response validation, GP-segmented mailbox netplay, integrated HPS behavioral wrapper, Rust GP codec, two-host raw-GP netplay, complete GP netplay outage recovery, shared-clock scaled video, core extension framing, fractional PCM pacing, real core-facing extension simulation, Rust host framing, paced status polling, serialized sessions, evidence auditing authenticated input admission and authenticated live-console fault scenarios session bootstrap live-console bootstrap integration progress-based liveness reset-fenced extension checks versioned transaction trailers owner-observed reset epochs integrated v2 network console, diagnostic fit probe reduced PCM ratio checks local C++ owner IPC bounded owner-word checks supervised private guests core-local reset epoch checks supervised v3 integration platform lifecycle composition portable guest launcher and ARM platform owner compatibility. Experiments 073–099 add the original 65C816 instruction subset, pooled-memory replay, autonomous fit-probe, stack/call coverage nested call rollback, exhaustive binary arithmetic and conditional control flow, the integrated stack/arithmetic probe, the vendor build handoff contract, explicit 65C816 interrupt boundaries, integrated pending-event rollback, its autonomous diagnostic, expanded register/address operations, indirect pointer acquisition, mutable-pointer replay, its autonomous diagnostic, the shared memory ALU matrix, read-modify-write coverage, integrated memory ALU netplay, its autonomous RMW diagnostic, extended stack/control paths, retained CPU scheduler state, packed-decimal arithmetic, full control pointer bank/stack behavior, bank-end data addressing, all block-move index widths, the decimal lookahead and integrated fit diagnostic, and the latest CPU MiSTer diagnostic interface to the default regression. Experiments 016, 017, 021–024, 061, 073, 074, 076–078, 081–082 and 084–086 and 088–090 and 092–097 and 099 also have optional Yosys synthesis entry points. Experiments 027–034, 036, 041, 042, 060, 075, 079, 083, 087, 091 and 098 have optional source-built open place-and-route entry points where specified; they do not program hardware. Experiments 039, 040, 049, 054, 058, 069 and 072 have optional ARM cross-target/QEMU execution entry points. Study 050 offers an optional pinned-framework/backend coverage audit. Studies 070–072 have optional native overlay fixtures (test-overlay.sh) and official ARM cross-links using a separately obtained upstream source tree; they are not required by the default regression. Studies 100–122 add an exhaustive CPU address aperture, manual controller and interrupt I/O, CPU-written PPU memory ports, planar tile samples, a shared physical RTL memory journal, automatic bounded instruction-slice correction, atomic confirmed tilemap presentation, a unified virtual CPU/DMA timebase, a structurally mapped autonomous diagnostic, an original playable field-driven game, buffered PPU reads/reverse DMA and iterative CPU arithmetic and automatic two-controller read, OAM, confirmed sprite rendering and combined Mode 0/1 BG1/OBJ composition and complete 256×224 three-background Mode 1 frame and direct/indirect HDMA scroll replay and clean-room APU bootstrap with original SPC700 execution, atomic ARAM, retained SPC timers, raw BRR decoding and live confirmed-only stereo diagnostic with independent emulator reference validation, and a consolidated autonomous diagnostic and official MiSTer source handoff. Each experiment also has its own test entry point. It generates temporary test vectors locally; no game ROM, external service, or account is required for execution; studies 051–055 initially download their locked cryptographic and system-random dependencies.

## Lab principles

- Write original logic, isolate experiments, and keep platform-specific interfaces outside portable cores.
- Reproduce results in simulation before claiming physical-device support.
- Use fixed-width state, deterministic inputs and replayable fixtures.
- Keep credentials, ROMs, personal data, and machine-specific files out of the repository.
- Never advertise a device, timing target or feature as verified until it has actually been tested.

## Before physical hardware

The instruction-level 65C816 decoder reaches all 256 byte values in
[study 093](experiments/093-65c816-scheduler/RESULTS.md); this is not
full ISA or SNES conformance. [Study 094](experiments/094-65c816-decimal/RESULTS.md) adds packed-decimal arithmetic, including 80,000 independent corpus executions; [Study 095](experiments/095-65c816-control-addressing/RESULTS.md) adds control pointer and emulation stack semantics, while [Study 096](experiments/096-65c816-data-addressing/RESULTS.md) tests bank-end data addressing with one documented refusal; [Study 097](experiments/097-65c816-block-widths/RESULTS.md) adds emulation and 8-bit-index block moves. The integrated original program uses
the memory ALU and RMW in [independent UDP replay](experiments/090-65c816-memory-netplay/RESULTS.md),
and the latest isolated [decimal lookahead diagnostic](experiments/098-65c816-decimal-fit/RESULTS.md)
has reproducible 54.32 MHz modeled routing evidence (after a 42.89 MHz rejected baseline), not physical
qualification. The default regression through 089 and the individual
090–099 tests passed. [Study 100](experiments/100-snes-memory-aperture/RESULTS.md) adds a conservative SNES CPU memory aperture and full WRAM replay while [Study 101](experiments/101-snes-cpu-io/RESULTS.md) adds boundary NMI/IRQ and manual controller state; the complete target still requires verified
restricted ISA cases, clock-cycle behavior, peripherals and the full
vendor/platform build.

The original console, HPS probe, shared-clock scanout, paced audio, public
core-extension framing, Rust host codec and ARM emulation have verified
offline evidence. See the [qualification audit](experiments/050-offline-qualification/RESULTS.md).
The latest [099 board-facing diagnostic](experiments/099-mister-65c816-diagnostic/README.md)
integrates the Study 098 CPU and bounded rollback into a separate
official-template evaluation project with verified standard HPS menu/reset
and complete simulated diagnostic raster. Its source-only vendor handoff
has 89 hashed inputs and is distinct from the earlier v3 owner.

The complete official MiSTer wrapper still requires a qualified build path:
the current open backend does not expose all required HPS/PLL identifiers
and has incomplete I/O standard configuration. The [v2 prepared core project with reduced PCM ratio](experiments/061-reduced-audio-ratio/README.md) and the [experimental v3 core-epoch project](experiments/065-core-epoch/README.md) are not deployable bitstreams. The v3 private owner is verified in simulation; the full pinned Main MiSTer application now cross-links with an opt-in source overlay (070), but activation and actual platform owner deployment remain unqualified. No physical programming is authorized by
any of the offline results.

The [prehardware handoff](experiments/109-snes-autonomous-diagnostic/HANDOFF.md) separates the prepared 099 first-board diagnostic, the larger structurally mapped 109 autonomous timed system and the still-unqualified production console.

## Next experiments

- Establish a full qualified board-framework build with official vendor tooling or a verified complete open-flow implementation.
- Qualify the shared port exclusion candidate (072) against remaining process/kernel and lifecycle paths, then design explicit recognized-core activation; verify physical CDC/clock constraints.
- Integrate the bounded bootstrap into an independent production network owner with secure out-of-band session-key provisioning and actual initial-state identity.
- Extend portable instruction and peripheral coverage; verify multi-writer/DMA behavior before targeting a complete commercial console.

Each experiment owns its README, source, result evidence and applicable
reproduction commands. New experiments live in their own numbered directory.
