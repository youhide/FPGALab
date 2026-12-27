# 054 · Bootstrap and authenticated console

The 052 live-console gameplay fixture now uses the 053 retryable
bootstrap. Both peers agree on a SHA-256 digest of the actual compiled
RTL simulator image, use OS-generated random material and complete
two successive authenticated epochs over a fault-injecting loopback
relay before starting the simulated consoles.

Run `bash test.sh` for native Linux. With the official Rust
`armv7-unknown-linux-musleabihf` target and QEMU user mode installed,
`bash test-arm.sh` builds the host as ARM hard-float machine code and
runs the same native RTL simulator subprocesses. Both scripts run
normal, recovering and permanent-loss scenarios. Neither writes a board.

[Study results](RESULTS.md)
