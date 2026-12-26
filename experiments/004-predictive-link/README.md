# Experiment 004 · Predictive Link

**Question:** Can a software peer and a live RTL rollback controller advance speculatively through missing inputs, then converge to the same timeline once delayed input datagrams arrive?

![Predictive Link architecture](architecture.svg)

This experiment combines [Frame Sync](../001-frame-sync), [Hybrid Link](../002-hybrid-link) and the [Rollback Engine](../003-rollback-engine). The software peer uses the Rust timeline; the hardware-model peer runs the reusable RTL controller and Rally circuit in an interactive Icarus Verilog process. Their predicted state is allowed to diverge temporarily. Corrected inputs trigger replay on the respective implementations.

## Run on Linux

```sh
cd experiments/004-predictive-link
bash test.sh
```

Three different fault schedules run automatically. Two additional tests cover exhaustion of the prediction window and conflicting duplicate packets. See [RESULTS.md](RESULTS.md) for the methodology, per-run data and limitations.

## How it works

1. Both peers execute a frame using the local input and the most recently confirmed remote input as a prediction.
2. Each peer redundantly schedules the last six local inputs. The test harness applies a deterministic loss/delay/duplication schedule in logical rounds. Actual delivered datagrams traverse UDP loopback sockets.
3. A peer accepts each remote input once, identifies a mismatching prediction, and commands its own rollback engine. The simulated RTL engine performs checkpoint restore and replay without publishing intermediate states.
4. Once all inputs through a barrier are confirmed, compare both complete states against a separate reference that receives every input correctly from the start.

The prediction window is 32 frames, matching the rollback engine's retained history. If it is exhausted, the peer refuses to advance; it does not discard needed history. Duplicates are idempotent; conflicting inputs are rejected.

## What this is not

The harness controls logical rounds and confirmation barriers, with deterministic impairment scheduling. All clocks are simulated or software-controlled, and all actual UDP deliveries are localhost. The test uses trace arrays for validation and deliberately sends redundant datagrams; it is not a bandwidth-efficient online production protocol, a real-time interactive game, a physical FPGA test, or proof that rollback is hidden by a real video/audio pipeline. It does not use persistent sessions, cryptographic authentication, NAT traversal or a public service.
