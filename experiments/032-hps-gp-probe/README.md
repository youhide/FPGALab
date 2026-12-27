# 032 · HPS general-purpose port probe

An isolated, original toggle/acknowledgment echo experiment exercises the
32-bit Cyclone V HPS general-purpose primitive exposed by the experimental
Mistral backend. This is a small pathfinder for a possible ARM-to-RTL
transport, not an implementation of the MiSTer host protocol.

The host establishes a stable 31-bit payload, toggles request, then holds its
payload until acknowledgment. The FPGA synchronizes the request toggle and
captures the payload under that bundled-data contract. Reset establishes a
fresh baseline after a settling interval; an abandoned old request is not
executed automatically.

```sh
bash test.sh
bash route.sh /tmp/hps-gp-route
```

The route uses the pinned 027 open-source toolchain and the public primitive
name; its Verilog black box is only an interface declaration. There is no
physical-device programming, HPS register access, or alteration of any OS.
See [RESULTS.md](RESULTS.md).
