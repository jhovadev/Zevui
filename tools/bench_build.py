#!/usr/bin/env python3
"""Measure cold / warm / edit-rebuild times of the framework build steps (DX budget)."""
import re, shutil, subprocess, sys, time, uuid
from pathlib import Path

FW = Path(__file__).resolve().parent.parent / "framework"
PROBE = FW / "src/ui/kit/core/sx.zig"
CASES = [
    ("cold", ["test"]),
    ("warm", ["test"]),
    ("cold", ["test", "-Denable_zstack=false", "-Denable_zlucide=false"]),
    ("warm", ["check"]),
    ("edit", ["test-core"]),
    ("edit", ["test-core", "-Dtest-filter=sx"]),
    ("edit", ["el-contract"]),
    ("edit", ["check"]),
    ("edit", ["test"]),
]

def run(kind, args):
    if kind == "cold":
        shutil.rmtree(FW / ".zig-cache", ignore_errors=True)
    orig = PROBE.read_text()
    if kind == "edit":
        PROBE.write_text(orig + f"\n// bench {uuid.uuid4()}\n")
    try:
        t0 = time.time()
        r = subprocess.run(["zig", "build", *args, "--summary", "line"], cwd=FW, capture_output=True, text=True)
        dt = time.time() - t0
    finally:
        PROBE.write_text(orig)
    m = re.search(r"Build Summary.*", r.stdout + r.stderr)
    print(f"{kind:5} zig build {' '.join(args):58} rc={r.returncode} {dt:6.2f}s  {m.group(0) if m else ''}")
    return r.returncode

if __name__ == "__main__":
    sys.exit(max(run(k, a) for k, a in CASES))
