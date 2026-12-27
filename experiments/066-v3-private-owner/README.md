# 066 · Version 3 private owner

Extend the 064 supervised private guest with the 065 core-local
generation handshake. Both ends of the bounded IPC protocol whitelist
the v3 identity, generation, arming and steady-state data transactions.
A reset unknown to the platform owner closes the old guest's path;
only an explicit fresh owner generation permits another guest launch.

Run `bash test.sh` with the local behavioral hps_io fixture, or set
`MISTER_TEMPLATE_DIR=/path/to/pinned/template` to test actual pinned
upstream hps_io. The test launches an original Rust worker twice
through the C++ supervisor on a private inherited endpoint.

[Study results](RESULTS.md)
