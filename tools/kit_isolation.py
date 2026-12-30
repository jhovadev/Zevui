#!/usr/bin/env python3
"""Install every kit item with the *native Zig CLI* into an empty project and test it alone.

    python3 tools/kit_isolation.py --cli packages/zevui-cli/zig-out/bin/zevui [--include-internal] [ids...]

The report is written to zig-out/kit-isolation-results.txt (ignored build output).

For each item: `zevui init` + `zevui add <id>` into a fresh temp project, then `zig test`
a root that imports only the installed file. DVUI adapters compile against the offline
contract (framework/testing/dvui_contract). Proves each dependency closure is complete.
"""
from __future__ import annotations
import argparse, json, subprocess, sys, tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
CONTRACT = REPO / "framework/testing/dvui_contract/dvui.zig"


def run(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cli", required=True)
    ap.add_argument("--zig", default="zig")
    ap.add_argument("--include-internal", action="store_true", help="also test kit-core/primitive/render/dvui layers")
    ap.add_argument("--report", default=str(REPO / "zig-out/kit-isolation-results.txt"))
    ap.add_argument("ids", nargs="*")
    a = ap.parse_args()
    cli = str(Path(a.cli).resolve())
    manifests = [json.loads(p.read_text()) for p in sorted((REPO / "registry/components").glob("*.json"))]
    sys.path.insert(0, str(REPO / "tools"))
    from kit_registry import is_internal
    kit = [m for m in manifests if m.get("source") == "native-ui-kit" and (not a.ids or m["id"] in a.ids)
           and (a.include_internal or a.ids or not is_internal(m["id"]))]
    failures, results = [], []
    for m in kit:
        with tempfile.TemporaryDirectory() as tmp:
            proj = Path(tmp)
            (proj / "build.zig").write_text("// placeholder for zevui init\n")
            (proj / "src").mkdir()
            steps = [run([cli, "init", "--project", "."], proj), run([cli, "add", m["id"], "--project", "."], proj)]
            target = m["files"][0]["target"][len("src/"):]
            (proj / "src/root.zig").write_text(f'test {{\n    @import("std").testing.refAllDecls(@import("{target}"));\n}}\n')
            installed = sorted(p.relative_to(proj / "src").as_posix() for p in (proj / "src").rglob("*.zig"))
            if m["category"] == "DVUI Adapters":
                test = run([a.zig, "test", "--dep", "dvui", "-Mroot=src/root.zig", f"-Mdvui={CONTRACT}"], proj)
            else:
                test = run([a.zig, "test", "src/root.zig"], proj)
            ok = all(s.returncode == 0 for s in steps) and test.returncode == 0
            line = f"{'PASS' if ok else 'FAIL'} {m['id']:28} files={len(installed) - 1:3}"
            results.append(line)
            print(line, flush=True)
            if not ok:
                failures.append(m["id"])
                print((steps[0].stderr + steps[1].stderr + test.stderr)[-1500:], file=sys.stderr)
    print(f"{len(kit) - len(failures)}/{len(kit)} kit items install+test in isolation via the native CLI")
    report = Path(a.report)
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text("\n".join(results) + f"\n{len(kit) - len(failures)}/{len(kit)} passed\n")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
