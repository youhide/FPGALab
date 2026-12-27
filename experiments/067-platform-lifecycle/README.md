# 067 · Platform lifecycle composition

Compose the bounded word component, v3 private C++ owner and supervised
Rust guest behind a single serialized platform lifecycle. Activation
requires explicit recognition of the v3 core and a read-only identity
probe. A stuck handshake poisons the lifecycle, shuts down the guest
and requires a separately observed reset before any new activation.

Run `bash test.sh` for the Linux C++14 owner/guest process fixture.
The optional read-only source audit records exact integration anchors
in the pinned Main_MiSTer checkout:

```sh
python3 audit-upstream.py /path/to/pinned/Main_MiSTer
```

The fixture uses abstract callbacks and a private inherited socket.
It neither edits the external project nor deploys a hardware driver.
[Study results](RESULTS.md).
