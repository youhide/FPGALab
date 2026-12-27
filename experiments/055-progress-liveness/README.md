# 055 · Progress-based session liveness

Authenticity alone does not establish current gameplay progress. The
previous network loop refreshed its idle timer for authenticated
duplicate, ACK-only and out-of-window input. This experiment requires new
admitted input or a strictly advancing peer acknowledgment to refresh the
timer. It exercises the exact prior bootstrap, RTL, GP transport and
oracle with authentic current-epoch frame-zero replays during outages.

Run `bash test.sh` for normal, recovery and permanent-loss scenarios.
Run `bash test-negative.sh` to reproduce the former policy's failure in
an isolated local fixture; the safe default never enables that policy.
[Study results](RESULTS.md).
