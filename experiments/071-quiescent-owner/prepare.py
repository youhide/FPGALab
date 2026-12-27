#!/usr/bin/env python3
"""Prepare the 070 overlay with quiescent bus admission and reap-only polling."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "070-main-owner-overlay"


def replace(path, old, new):
    data = path.read_text()
    if data.count(old) != 1:
        raise ValueError(f"unexpected source anchor: {path.name}")
    path.write_text(data.replace(old, new, 1))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    a = p.parse_args()
    subprocess.run([sys.executable, str(BASE / "prepare.py"),
                    str(a.source), str(a.output)], check=True)
    target = a.output.resolve() / "fpgalab"
    for name in ("runtime.cpp", "defer_gate.hpp"):
        shutil.copy2(HERE / name, target / name)
    replace(target / "supervisor.hpp", "void poll(uint64_t now_ms);",
            "void poll(uint64_t now_ms, bool permit_io = true);")
    replace(target / "supervisor.cpp", "void GuestSupervisor::poll(uint64_t now_ms){",
            "void GuestSupervisor::poll(uint64_t now_ms, bool permit_io){")
    replace(target / "supervisor.cpp", "if(session_&&!session_->poll(now_ms))",
            "if(permit_io&&session_&&!session_->poll(now_ms))")
    replace(target / "platform.hpp", "void poll(uint64_t now_ms);",
            "void poll(uint64_t now_ms, bool permit_io = true);\n"
            "    void fail_closed(uint64_t now_ms);")
    replace(target / "platform.cpp", "void PlatformOwner::poll(uint64_t now){",
            "void PlatformOwner::fail_closed(uint64_t now){fault();guest_.cancel(now);}\n"
            "void PlatformOwner::poll(uint64_t now, bool permit_io){")
    replace(target / "platform.cpp", "guest_.poll(now);",
            "guest_.poll(now, permit_io);")
    print("Prepared quiescent owner candidate; no activation call site.")


if __name__ == "__main__":
    main()
