# 051 · Authenticated session envelope

A Rust HMAC-SHA256 envelope authenticates the existing session agreement
and input datagrams before any peer-window mutation. Control and input
messages have separate domains; sender role and the exact wire bytes are
authenticated. The existing 026 nonce exchange binds data to the current
epoch without changing the RTL or the rollback window.

Run `bash test.sh` from this directory. Cargo resolves locked RustCrypto
dependencies; the initial dependency download requires internet access.
All subsequent tests use only the local machine and loopback UDP.

[Study results](RESULTS.md) · [Session agreement](../026-session-agreement/README.md)
