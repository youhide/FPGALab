# 058 · Owner-observed reset epoch

The exclusive platform owner supplies a never-reused lifecycle generation.
The host guard verifies it before and after each transaction boundary;
an observed reset invalidates old receipts, forces deselection and poisons
the old port. Only explicit reconstruction after reset can start a fresh
mailbox session.

Run `bash test.sh` for native Linux. When the exact pinned MiSTer template
is available, set `MISTER_TEMPLATE_DIR` to run against actual hps_io RTL.
With the Rust ARMv7 musl hard-float target and QEMU user-mode installed,
`bash test-arm.sh` cross-builds the same host.

The generation API is an owner contract, not a physical reset detector.
No register mapping, independent HPS access or device programming is
performed. [Study results](RESULTS.md).
