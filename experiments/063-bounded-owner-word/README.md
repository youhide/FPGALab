# 063 · Bounded owner-word handshake

The actual pinned Main_MiSTer word helper contains two ACK wait loops
without explicit deadlines. A local nonblocking IPC server does not
make a blocking hardware callback safe. This study implements an
original bounded handshake component for use inside the existing
platform bus owner, with read-count and monotonic-time budgets,
owner-generation checks and terminal failure.

Run `bash test.sh` for the callback model, address/undefined-behavior
sanitizer checks and local IPC integration. The optional read-only
source audit checks the exact pinned upstream `fpga_io.cpp`:

```sh
python3 audit-upstream.py /path/to/pinned/Main_MiSTer/fpga_io.cpp
```

The component uses abstract callbacks, not device mappings or a
replacement electrical interface. No physical register or device is
accessed. [Study results](RESULTS.md).
