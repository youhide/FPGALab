# 090 · 65C816 memory ALU netplay

![Input-only UDP and memory ALU rollback evidence](evidence.svg)

The previous mutable-pointer console now executes the newer memory
ALU and read-modify-write paths: ADC (dp) obtains its operand through
a real mutable RAM pointer, STA (dp) writes the result, and INC dp
updates a separate frame counter. Native IRQ/NMI handlers continue
to use the real stack and update a separate event counter.

Two independent live RTL instances run at different host paces.
They send only input values and cumulative acknowledgments through a
local UDP relay that deliberately drops, delays, duplicates and
reorders messages. Each instance applies the late inputs with its
own bounded rollback controller. Complete RAM and architectural
checkpoint state are compared against a separate mathematical oracle
at local confirmation boundaries.

```sh
bash test.sh
# Optional structural mapping:
bash synth.sh
```

The UDP test is an isolated loopback fixture, not a production network
protocol, Internet service, or hardware latency benchmark. It does
not transmit video or memory state to the other peer.
No commercial ROM or physical device is needed.

[Study results](RESULTS.md)
