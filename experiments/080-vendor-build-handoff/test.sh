#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
PYTHONDONTWRITEBYTECODE=1 python3 tests/contract.py
if [[ -n "${MISTER_TEMPLATE_DIR:-}" ]]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/first"
  python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/second"
  cmp "$tmp/first/FPGALAB_VENDOR_INPUT.json" "$tmp/second/FPGALAB_VENDOR_INPUT.json"
  python3 - "$tmp/first" <<'PY'
import json,sys
from pathlib import Path
root=Path(sys.argv[1])
i=json.loads((root/"FPGALAB_VENDOR_INPUT.json").read_text())
e=json.loads((root/"FPGALAB_VENDOR_EVIDENCE.json").read_text())
assert i["device"]=="5CSEBA6U23I7" and i["candidate"]=="065-core-epoch"
assert i["multicorner"] and i["compile_workers"]==2
assert "TIMEQUEST_MULTICORNER_ANALYSIS ON" in (root/"Template.qsf").read_text()
assert "NUM_PARALLEL_PROCESSORS 2" in (root/"Template.qsf").read_text()
assert e["stage"]=="prepared_only" and e["tool_version"] is None
assert not e["hardware_qualified"] and not e["programming_allowed"]
assert not (root/"output_files").exists()
print(f"PASS pinned v3 project, {len(i['input_sha256'])} exact prepared input hashes, two identical manifests; no tool invoked or output generated")
PY
  if python3 build.py "$MISTER_TEMPLATE_DIR" "$tmp/first" >/dev/null 2>&1;then
    echo "existing output accepted" >&2;exit 1
  fi
fi
