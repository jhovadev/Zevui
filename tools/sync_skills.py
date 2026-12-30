#!/usr/bin/env python3
"""Keep the zevui-components Agent Skill single-sourced.

    python3 tools/sync_skills.py --check   # CI / `just check`
    python3 tools/sync_skills.py --write   # repair mirrors from the canonical file

Canonical: skills/zevui-components/SKILL.md
Mirrors:   .agents/skills/zevui-components/SKILL.md  -> relative symlink to the canonical file
           packages/zevui-cli/SKILL.md               -> byte copy (npm tarballs drop symlinks)
"""
from __future__ import annotations
import argparse, os, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
CANON = REPO / "skills/zevui-components/SKILL.md"
LINK = REPO / ".agents/skills/zevui-components/SKILL.md"
COPY = REPO / "packages/zevui-cli/SKILL.md"

def problems() -> list[str]:
    out = []
    if not CANON.is_file() or CANON.is_symlink():
        return [f"missing canonical {CANON.relative_to(REPO)}"]
    data = CANON.read_bytes()
    if not LINK.is_symlink() or LINK.resolve() != CANON.resolve():
        out.append(f"{LINK.relative_to(REPO)} must be a symlink to the canonical SKILL.md")
    if not COPY.is_file() or COPY.read_bytes() != data:
        out.append(f"{COPY.relative_to(REPO)} differs from the canonical SKILL.md")
    return out

def write() -> None:
    if not CANON.is_file():
        seed = next((p for p in (COPY, LINK) if p.is_file()), None)
        if seed is None:
            raise SystemExit("no SKILL.md found to seed the canonical copy")
        CANON.parent.mkdir(parents=True, exist_ok=True)
        CANON.write_bytes(seed.read_bytes())
    LINK.parent.mkdir(parents=True, exist_ok=True)
    if LINK.exists() or LINK.is_symlink():
        LINK.unlink()
    os.symlink(os.path.relpath(CANON, LINK.parent), LINK)
    COPY.write_bytes(CANON.read_bytes())

def main() -> int:
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--check", action="store_true")
    g.add_argument("--write", action="store_true")
    a = ap.parse_args()
    if a.write:
        write()
    p = problems()
    for line in p:
        print(f"skills: {line}", file=sys.stderr)
    if not p:
        print("skills: canonical SKILL.md and mirrors are in sync")
    return 1 if p else 0

if __name__ == "__main__":
    sys.exit(main())
