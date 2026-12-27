# 047 · Paced mailbox polling

A bounded adaptive waiting policy wraps the existing mailbox bus without
altering its commands, acknowledgment, or correctness oracle. A busy
status read triggers increasing waits from 2 to 128 microseconds. Nonbusy
status or a new command resets the delay. Physical waiting, if implemented
later, belongs to the platform adapter; the simulator progresses the
modeled clock explicitly during waits.

```sh
bash test.sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
```

See [RESULTS.md](RESULTS.md). There is no physical HPS access.
