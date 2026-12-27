# 052 · Authenticated console netplay

Two live SystemVerilog consoles use the existing Rust GP-mailbox host,
bounded rollback window and independent peer pacing. This experiment
places the authenticated session envelope from 051 at the input boundary.
A real UDP loopback relay forwards the two nonce exchanges and then
injects wrong tags and packets from the previous epoch, including during
a legitimate-traffic outage.

Run `bash test.sh` from this directory with Rust, Bash, GNU timeout and
Icarus Verilog. The script runs normal, recovering and permanent outage
scenarios using the same reference and hardware checks as 038/040.

[Study results](RESULTS.md) · [Authenticated envelope](../051-authenticated-session/README.md)
