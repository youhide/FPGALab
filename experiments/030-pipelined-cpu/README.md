# 030 · Multi-stage instruction core

The original CPU in 010 executes decode and ALU work in one execute stage.
The 029 integrated-console routing trace identifies a long program-counter
to general-register path. This study tests a non-overlapped multi-stage
alternative: fetch, decode/operand capture, execute and register commit.

The architectural 256-bit checkpoint format and transactional CPU interface
are unchanged. Frame state still counts instructions, not implementation
clocks. The new implementation uses additional internal cycles but does not
publish intermediate pipeline state. A restore is accepted only when idle.

This is not an instruction-per-cycle, overlapping superscalar pipeline.
The historic 010/022/029 source is preserved; the scripts replace exactly
one CPU source while retaining the same integration harness.

## Reproduce

```sh
bash test.sh
bash route.sh /tmp/console-pipelined-route
```

The Linux checks reuse the 029 autonomous test, the Rust CPU oracle from
010, and the two-host UDP/RTL console test from 019/022. Optional synthesis
and place-and-route use the pinned open flow from 027. No physical hardware
is involved. See [RESULTS.md](RESULTS.md).
