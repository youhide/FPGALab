# 053 · Session bootstrap

The authenticated session envelope now has a bounded, retryable startup
state machine. A session owner can request 32-byte random secrets and
16-byte nonces from the operating-system CSPRNG. The actual distribution
of a secret is intentionally outside the protocol. Neither a secret nor
a nonce is generated from clock values or an application PRNG.

Run `bash test.sh` in this directory. Locked Rust dependencies include
[getrandom 0.3.4](https://docs.rs/getrandom/0.3.4/getrandom/). Tests use
local random generation and loopback sockets, not a service or board.

[Study results](RESULTS.md)
