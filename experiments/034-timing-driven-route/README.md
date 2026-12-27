# 034 · Timing-driven routing

The default open-flow placement of the integrated 031 console missed the
50 MHz target at final signoff-model analysis. Study 033's staged restore
variant passed functional tests but worsened the measured timing. This
experiment therefore preserves the exact 031 netlist and compares explicit backend settings at seed 1 and seed 3:

- `--placer-heap-timingweight 20` (default is 10).
- `--tmg-ripup` (experimental timing-driven rip-up during routing).

No functional RTL changes or timing exceptions are applied. The constraint
remains 50 MHz and a successful candidate requires all timing samples and
a zero process exit.

```sh
bash route.sh /tmp/console-weight20 weight20
bash route.sh /tmp/console-ripup ripup
bash route.sh /tmp/console-ripup-seed3 ripup-seed3
bash route.sh /tmp/console-ripup-weight20 ripup-weight20
```

The route-only study reuses 031's Linux functional verification; it does not
introduce a separate functional test. All routing is offline, on the pinned
027 tools. No hardware is programmed. See [RESULTS.md](RESULTS.md).
