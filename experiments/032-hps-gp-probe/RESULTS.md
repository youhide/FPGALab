# 032 · HPS GP probe — results

![Isolated HPS general-purpose primitive experiment](evidence.svg)

## Simulation

A behavioral host sends 384 transactions in three reset-aligned sessions.
Both initial toggle phases are covered. The host varies sub-clock phase and
idle times while maintaining the bundled-data contract. The RTL returns the
exact transformed 31-bit payload and acknowledgment, with stable results
during idle periods. The monitor observes exactly 384 completion events.

This simulation verifies the protocol logic, **not metastability or physical
CDC closure**. The data must be held stable long enough before and after
request; this needs separate physical timing constraints and characterization
on a real HPS bridge. Reset must be coordinated with the peer. No persistent
in-flight operation recovery or full mailbox protocol is implemented.

## Offline place-and-route

The [pinned nextpnr architecture source](https://github.com/YosysHQ/nextpnr/blob/62e659ed6748e9f60b2a4aa25dd4fe79a9605881/mistral/globals.cc#L45-L56)
explicitly binds 32 GP inputs and outputs. The [official pinned MiSTer
template](https://github.com/MiSTer-devel/Template_MiSTer/blob/d6324f239f43d3b357ddcd82326e10533e32af6e/sys/sys_top.v#L281-L285)
uses that same primitive name. The experiment deliberately implements its
own protocol and does not touch the template's HPS protocol.

Using the pinned 027 toolchain and exact device 5CSEBA6U23I7, the isolated
primitive packed and routed. The model reported 500.00 MHz at placement,
293.86 MHz after routing and 337.50 MHz at final analysis, with exit 0.
These correspond to modeled synchronous paths inside this tiny probe,
**not actual GP throughput, HPS link speed or asynchronous timing signoff**.

| Backend resource | Count |
|---|---:|
| HPS MPU GP primitive | 1 |
| MISTRAL_COMB | 28 |
| MISTRAL_FF | 70 |
| MISTRAL_IO | 3 |
| MISTRAL_M10K | 0 |

The local candidate hash and measured timing samples are in
[measurements.json](measurements.json).

The complete MiSTer framework, PLLs, SDRAM bridges, I/O electrical
configuration, HPS lifecycle and ARM driver remain unqualified. No actual
HPS registers were read or written. No hardware was programmed and no
bitstream is distributed.
