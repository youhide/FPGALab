# 037 · Rust GP port driver

A board-neutral Rust codec implements the existing 018 mailbox `Bus` trait
on top of the segmented GP transport from 035. The codec itself owns the
request phase and segment encoding, so the simulated port is only a raw
32-bit word transport. A future ARM integration can implement the narrow
`Port` interface after physical qualification.

```sh
bash test.sh
```

Seven Rust unit tests exercise uncertain acknowledgments, bounded timeout,
reset, invalid address, invalid response, explicit bus errors and rejection
of a nonbaseline session. A real RTL process receives raw GP words and
executes the original pooled mailbox console.

See [RESULTS.md](RESULTS.md). No /dev/mem, board registers, actual ARM driver,
hardware programming or physical CDC is used.
