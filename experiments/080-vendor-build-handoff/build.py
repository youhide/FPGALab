#!/usr/bin/env python3
"""Prepare/compile a pinned local evaluation project; never access a board."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import signal
import subprocess

HERE = Path(__file__).resolve().parent
LAB = HERE.parents[1]
TARGET = "5CSEBA6U23I7"
REQUIRED = ("Template.flow.rpt", "Template.fit.rpt", "Template.sta.rpt",
            "Template.pin", "Template.rbf", "Template.sof")
REVIEW = ("Review every timing corner, setup/hold/recovery/removal and unconstrained paths.",
          "Review fitted device, I/O bank voltages, pin mapping and warnings.",
          "Review the full HPS/PLL/clock configuration and reset/CDC behavior.",
          "Validate host activation and the hardware test procedure separately.")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def safe_file(path):
    return path.is_file() and not path.is_symlink() and path.resolve() == path


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def qualified_version(version):
    return bool(re.search(r"\bVersion\s+17\.0\.2\s+Build\s+602\b", version, re.I)
                and re.search(r"\b(?:Lite|Standard) Edition\b", version, re.I))


def prepare_candidate(template, output):
    # Reuse the complete hash-checked v3 framework preparation rather than
    # inventing another platform wrapper or copying an already-built one.
    prepared = runpy.run_path(str(HERE.parent / "065-core-epoch" / "prepare.py"))
    prepared["prepare"](template, output)
    qsf = output / "Template.qsf"
    content = qsf.read_text()
    changes = (
        ("TIMEQUEST_MULTICORNER_ANALYSIS OFF", "TIMEQUEST_MULTICORNER_ANALYSIS ON"),
        ("NUM_PARALLEL_PROCESSORS ALL", "NUM_PARALLEL_PROCESSORS 2"),
    )
    for old, new in changes:
        if content.count(old) != 1:
            raise ValueError(f"unexpected template assignment: {old}")
        content = content.replace(old, new, 1)
    qsf.write_text(content)
    if f"-name DEVICE {TARGET}" not in (output / "sys/sys.tcl").read_text():
        raise ValueError("wrong pinned device")
    manifest = output / "FPGALAB_BUILD_MANIFEST.json"
    data = json.loads(manifest.read_text())
    if data.get("hardware_qualified") is not False or data.get("extension_revision") != "065-core-epoch":
        raise ValueError("unexpected candidate revision")
    data["vendor_profile"] = "multicorner, two compile workers"
    data["status"] = "vendor build handoff; not compiled or programmed"
    write_json(manifest, data)
    files = {}
    for path in sorted(output.rglob("*")):
        if path.is_symlink():
            raise ValueError("symlink in prepared project")
        if path.is_file():
            files[path.relative_to(output).as_posix()] = digest(path)
    write_json(output / "FPGALAB_VENDOR_INPUT.json", {
        "device": TARGET, "project": "Template", "revision": "Template",
        "candidate": "065-core-epoch", "input_sha256": files,
        "multicorner": True, "compile_workers": 2,
        "hardware_qualified": False, "programming_allowed": False})
    return files


def verify_inputs(output, inventory):
    # Fail before invoking the tool if any prepared input changed or appeared.
    actual = {}
    for path in sorted(output.rglob("*")):
        if path.is_symlink():
            raise ValueError("symlink in prepared project")
        if path.is_file():
            name = path.relative_to(output).as_posix()
            if name == "FPGALAB_VENDOR_INPUT.json":
                continue
            actual[name] = digest(path)
    if actual != inventory:
        raise ValueError("prepared input inventory changed")


def evidence(output, exit_code, tool_version):
    root = output / "output_files"
    artifacts = {}
    missing = []
    for name in REQUIRED:
        p = root / name
        if safe_file(p) and p.stat().st_size > 0:
            artifacts[name] = {"sha256": digest(p), "bytes": p.stat().st_size}
        else:
            missing.append(name)
    completed = exit_code == 0 and not missing and qualified_version(tool_version)
    return {
        "stage": "compile_finished_review_required" if completed else "compile_incomplete",
        "compile_returncode": exit_code, "tool_version": tool_version,
        "output_inventory": artifacts, "missing_outputs": missing,
        "review_required": list(REVIEW),
        "hardware_qualified": False, "programming_allowed": False,
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("template", type=Path)
    p.add_argument("output", type=Path)
    p.add_argument("--quartus-sh", type=Path,
                   help="Explicit official 17.0.2 Build 602 executable; omit for prepare-only")
    args = p.parse_args()
    template = args.template.resolve(strict=True)
    if args.output.exists() or args.output.is_symlink():
        p.error("output must be new")
    output = args.output.resolve()
    if (output == LAB or LAB in output.parents or output == template
            or template in output.parents or output in template.parents):
        p.error("output must be outside both source trees")
    tool_version = None
    tool = None
    if args.quartus_sh:
        tool = args.quartus_sh.resolve(strict=True)
        if tool.name != "quartus_sh" or not tool.is_file() or not os.access(tool, os.X_OK):
            p.error("expected installed quartus_sh executable")
        v = subprocess.run([str(tool), "--version"], capture_output=True, text=True, timeout=20)
        tool_version = v.stdout.strip()
        if v.returncode or not qualified_version(tool_version):
            p.error("expected Quartus Prime 17.0.2 Build 602 Lite or Standard")
    try:
        inventory = prepare_candidate(template, output)
        verify_inputs(output, inventory)
    except (ValueError, OSError) as exc:
        p.error(str(exc))
    if tool is None:
        result = {"stage": "prepared_only", "tool_version": None,
                  "input_files": len(inventory), "review_required": list(REVIEW),
                  "hardware_qualified": False, "programming_allowed": False}
        write_json(output / "FPGALAB_VENDOR_EVIDENCE.json", result)
        print(json.dumps(result, indent=2))
        return 0

    # A source-only build. No quartus_pgm, JTAG, SSH, host install or device access.
    # Keep the complete log and output files local for human timing/electrical review.
    status = 124
    with (output / "quartus-flow.log").open("wb") as log:
        child = subprocess.Popen(
            [str(tool), "--flow", "compile", "Template", "-c", "Template"],
            cwd=output, stdout=log, stderr=subprocess.STDOUT,
            start_new_session=True)
        try:
            status = child.wait(timeout=5400)
        except subprocess.TimeoutExpired:
            # Quartus starts multiple executables; stop this private process
            # group, not an arbitrary compiler process elsewhere on the host.
            try:
                os.killpg(child.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                child.wait(timeout=5)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(child.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                child.wait()
            log.write(b"\nFPGALAB: compile launcher timed out; no qualification.\n")
    result = evidence(output, status, tool_version)
    result["input_manifest_sha256"] = digest(output / "FPGALAB_VENDOR_INPUT.json")
    result["flow_log_sha256"] = digest(output / "quartus-flow.log")
    write_json(output / "FPGALAB_VENDOR_EVIDENCE.json", result)
    print(json.dumps(result, indent=2))
    return 0 if result["stage"] == "compile_finished_review_required" else 1


if __name__ == "__main__":
    raise SystemExit(main())
