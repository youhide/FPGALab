# 044 · Fractional PCM pacing

A board-neutral fractional accumulator produces a nominal 48,000 PCM
sample enable per 50 MHz source clock. A confirmed sample is consumed only
when that enable occurs. If there is no available sample, the held signed
16-bit output becomes explicit silence at the sample boundary.

```sh
bash test.sh
```

No generated clock or physical output interface is involved. See
[RESULTS.md](RESULTS.md).
