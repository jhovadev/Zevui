#!/usr/bin/env python3
"""Generate canonical schema-1 component manifests for the native UI kit.

    python3 tools/kit_registry.py generate   # write registry/components/<id>.json for every kit file
    python3 tools/kit_registry.py check      # fail if any kit manifest is stale/missing/orphaned

Source of truth: framework/src/ui/kit/**.zig. Description = first `//!` line;
registryDependencies = relative @imports (resolved to the owning item). Existing hand-written
manifests (action, calendar, ...) are never touched; kit items that would collide are prefixed `kit-`.
"""
from __future__ import annotations
import json, re, sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
KIT = REPO / "framework/src/ui/kit"
REG = REPO / "registry/components"
GENERATED_MARK = "native-ui-kit"
LEGACY = {"action", "calendar", "checkbox", "heatmap", "input", "progress", "separator", "tokens"}
CATEGORY = {"actions": "Actions", "layout": "Layout", "data_display": "Data Display", "forms": "Forms",
            "navigation": "Navigation", "overlays": "Overlays", "feedback": "Feedback", "utilities": "Utilities",
            "ai": "AI Elements"}
AI_SHARED = {"message"}
TITLE = {"otp": "OTP", "ui": "UI", "svg": "SVG", "dvui": "DVUI"}
# Internal framework layers: installable only as dependency-closure units of public components.
INTERNAL_PREFIXES = ("kit-core-", "kit-primitive-", "kit-render-", "kit-dvui-")
# adapters/ bridge external sibling repos (../zstack, ../zlucide); they are linked by build
# flags, never copied into user projects by the CLI.
EXCLUDED_DIRS = {"adapters"}

def is_internal(cid: str) -> bool:
    return cid.startswith(INTERNAL_PREFIXES)

IMPORT = re.compile(r'@import\("([^"]+\.zig)"\)')


def title(stem: str) -> str:
    return " ".join(TITLE.get(p, p.capitalize()) for p in stem.split("_"))


def item_id(rel: str) -> str | None:
    parts = rel.split("/")
    stem = Path(rel).stem.replace("_", "-")
    if rel == "kit.zig" or parts[0] in EXCLUDED_DIRS:
        return None
    if parts[0] == "components":
        return f"kit-{stem}" if stem in LEGACY else stem
    return {"core": "kit-core-", "primitives": "kit-primitive-", "render": "kit-render-", "dvui": "kit-dvui-"}[parts[0]] + stem


def scan() -> dict[str, dict]:
    items: dict[str, dict] = {}
    for path in sorted(KIT.rglob("*.zig")):
        rel = path.relative_to(KIT).as_posix()
        cid = item_id(rel)
        if cid is None:
            continue
        src = path.read_text(encoding="utf8")
        doc = next((l[3:].strip() for l in src.splitlines() if l.startswith("//!")), "")
        deps: list[str] = []
        for imp in IMPORT.findall(src):
            target = (path.parent / imp).resolve()
            try:
                dep_rel = target.relative_to(KIT.resolve()).as_posix()
                dep = item_id(dep_rel)
            except ValueError:  # outside the kit: the bridge reuses the existing `tokens` item
                if target == (REPO / "framework/src/ui/tokens.zig").resolve():
                    dep = "tokens"
                else:
                    raise SystemExit(f"{rel}: unsupported import outside kit: {imp}")
            if dep and dep != cid and dep not in deps:
                deps.append(dep)
        parts = rel.split("/")
        kind = parts[0]
        if kind == "components":
            category = CATEGORY[parts[1]]
            renderer = "Pure Zig model (headless); DVUI adapter where kit-dvui-* provides one"
        elif kind == "dvui":
            category = "DVUI Adapters"
            renderer = "DVUI"
        else:
            category = {"core": "Kit Core", "primitives": "Kit Primitives", "render": "Kit Render"}[kind]
            renderer = "Pure Zig (no DVUI)"
        name = title(Path(rel).stem)
        if kind == "components" and Path(rel).stem in AI_SHARED:
            category += " · AI Elements"
        module = rel[:-4].replace("/", ".")
        usage = (f'const {Path(rel).stem} = @import("components/kit/{rel}");'
                 if kind != "dvui" else
                 f'const {Path(rel).stem} = @import("components/kit/{rel}"); // needs the app\'s dvui module')
        items[cid] = {
            "schema": 1,
            "id": cid,
            "name": name if kind == "components" else f"Kit {name}",
            "category": category,
            "description": doc or f"{name} ({module})",
            "status": "experimental",
            "zig": "0.17.1",
            "renderer": renderer,
            "source": GENERATED_MARK,
            "files": [{"source": f"framework/src/ui/kit/{rel}", "target": f"src/components/kit/{rel}"}],
            "registryDependencies": deps,
            "usage": usage,
        }
    return items


def render(m: dict) -> str:
    return json.dumps(m, indent=2, ensure_ascii=False) + "\n"


def main(argv: list[str]) -> int:
    cmd = argv[1] if len(argv) > 1 else "check"
    items = scan()
    clash = set(items) & LEGACY
    if clash:
        raise SystemExit(f"ID collision with legacy manifests: {sorted(clash)}")
    existing = {p.stem: p for p in REG.glob("*.json")
                if json.loads(p.read_text(encoding="utf8")).get("source") == GENERATED_MARK}
    stale = []
    for cid, m in items.items():
        p = REG / f"{cid}.json"
        if cmd == "generate":
            p.write_text(render(m), encoding="utf8")
        elif not p.is_file() or p.read_text(encoding="utf8") != render(m):
            stale.append(cid)
    orphans = sorted(set(existing) - set(items))
    if cmd == "generate":
        for o in orphans:
            existing[o].unlink()
        print(f"Generated {len(items)} kit manifests ({sum(1 for c in items.values() if c['files'][0]['source'].count('/components/'))} components); removed {len(orphans)} orphan(s)")
        return 0
    if stale or orphans:
        print(f"Kit manifests stale: {stale[:8]} orphans: {orphans[:8]} — run python3 tools/kit_registry.py generate", file=sys.stderr)
        return 1
    public = sum(1 for c in items if not is_internal(c))
    print(f"Verified {len(items)} generated kit manifests ({public} public components, {len(items) - public} internal layers)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
