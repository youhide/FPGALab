#!/usr/bin/env python3
"""Official vendor version/manifest gate, no programmer."""
import importlib.util,sys
from pathlib import Path
from prepare import prepare
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("vendor",HERE.parent/"080-vendor-build-handoff/build.py")
vendor=importlib.util.module_from_spec(spec);spec.loader.exec_module(vendor)
def prepare_candidate(template,output):
    prepare(template,output)
    files={}
    for path in sorted(output.rglob("*")):
        if path.is_symlink():raise ValueError("symlink in prepared candidate")
        if path.is_file():files[path.relative_to(output).as_posix()]=vendor.digest(path)
    vendor.write_json(output/"FPGALAB_VENDOR_INPUT.json",{
        "device":vendor.TARGET,"project":"Template","revision":"Template",
        "candidate":"122-latest-system-diagnostic","input_sha256":files,
        "multicorner":True,"compile_workers":2,"hardware_qualified":False,"programming_allowed":False})
    return files
vendor.prepare_candidate=prepare_candidate
vendor.REVIEW=vendor.REVIEW[:-1]+("Review latest diagnostic framework and menu reset; no audio pins or external memory are driven.",)
if __name__=="__main__":raise SystemExit(vendor.main())
