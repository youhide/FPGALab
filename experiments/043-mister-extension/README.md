# 043 · MiSTer core extension framing

An original 16-bit framed protocol for the public EXT_BUS interface of the
pinned MiSTer template's hps_io component. This is an alternative to directly
taking ownership of the Cyclone V GP hard primitive that the MiSTer system
itself uses. It transports the existing GP segment words into the board-neutral
mailbox path.

```sh
bash test.sh
```

The RTL claims only an explicitly recognized extension prefix, never an
otherwise ordinary framework transaction or file-transfer session. It
discards an incomplete publication when the transaction ends. No hardware
is accessed. See [RESULTS.md](RESULTS.md).
