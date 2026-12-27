# 056 · Reset-fenced MiSTer extension

The previous extension decoder restarted at the first-word state after
reset even if the host still held its transaction selected. A reset
fence now suppresses claims until the downstream GP initialization
interval has elapsed and the host bus has returned idle. Stale words
from the interrupted frame cannot become a new command prefix.

Run `bash test.sh` to reproduce the previous failure and verify the
corrected decoder. To additionally test the actual pinned hps_io RTL:

```sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test.sh
MISTER_TEMPLATE_DIR=/path/to/pinned/template bash test-wrapper.sh
python3 prepare.py /path/to/pinned/template /tmp/fpgalab-reset-fenced
```

The latter prepares the new evaluation candidate, not a deployable
bitstream. It preserves the validated 045 upstream manifest and replaces
only the copied local extension source with its new hash. Do not program
a board using offline simulation alone.

[Study results](RESULTS.md)
