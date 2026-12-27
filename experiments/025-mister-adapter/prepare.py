#!/usr/bin/env python3
"""Create a separate local Quartus evaluation project from a pinned upstream template.

Only manifest-listed verified files are copied; neither the upstream checkout nor
this repository is modified. No framework source or bitstream is published.
"""
import argparse
import hashlib
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXPERIMENTS = HERE.parent
MANIFEST = json.loads((HERE / "template-manifest.json").read_text())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def prepare(source, output):
    source = source.resolve(strict=True)
    if output.exists() or output.is_symlink():
        raise ValueError("output already exists")
    output = output.resolve()
    lab_root = EXPERIMENTS.parent
    if source == output or source in output.parents or lab_root == output or lab_root in output.parents:
        raise ValueError("output must be outside the upstream template and public lab checkout")
    # Validate all bytes before creating any output. Copy exactly the verified bytes,
    # not a second read of a potentially changing source checkout.
    verified = {}
    for name, expected in MANIFEST["files"].items():
        candidate = source / name
        if not candidate.is_file() or candidate.resolve() != candidate:
            raise ValueError(f"missing or non-regular pinned template file: {name}")
        data = candidate.read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f"template file differs from pinned revision: {name}")
        verified[name] = data
    original = {
        "Template.sv": HERE / "rtl/mister_emu.sv",
        "rtl/fpgalab_board_selftest.sv": EXPERIMENTS / "023-board-selftest/rtl/board_selftest.sv",
        "rtl/fpgalab_status_video.sv": EXPERIMENTS / "024-board-status-video/rtl/status_video.sv",
        "rtl/fpgalab_rally.sv": EXPERIMENTS / "001-frame-sync/rtl/rally.sv",
        "rtl/fpgalab_rollback_engine.sv": EXPERIMENTS / "003-rollback-engine/rtl/rollback_engine.sv",
        "vectors.mem": EXPERIMENTS / "023-board-selftest/vectors.mem",
    }
    original_bytes = {name: origin.read_bytes() for name, origin in original.items()}
    output.mkdir()
    for name, data in verified.items():
        destination = output / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(data)
    for name, data in original_bytes.items():
        (output / name).write_bytes(data)
    assignments = ["set_global_assignment -name SDC_FILE Template.sdc"]
    assignments += [
        f"set_global_assignment -name SYSTEMVERILOG_FILE {name}"
        for name in original if name.endswith(".sv")
    ]
    (output / "files.qip").write_text("\n".join(assignments) + "\n")
    (output / "FPGALAB_BUILD_MANIFEST.json").write_text(json.dumps({
        "template_revision": MANIFEST["revision"],
        "local_sources": {name: digest(output / name) for name in original},
        "quartus_project": "Template.qpf",
        "status": "prepared only; not compiled with Quartus or programmed"
    }, indent=2) + "\n")
    print(f"Prepared {len(MANIFEST['files'])} verified external files and {len(original)} lab files; no Quartus build performed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("template", type=Path, help="clean extracted pinned template revision")
    parser.add_argument("output", type=Path, help="new local build directory")
    args = parser.parse_args()
    prepare(args.template, args.output)
