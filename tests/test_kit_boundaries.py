"""One-way dependency graph: zevui kit core <- adapters -> ../zstack, ../zlucide (stdlib only)."""
from __future__ import annotations

import importlib.util
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KIT = ROOT / "framework/src/ui/kit"
MODULE = re.compile(r'@import\("([^"/]+)"\)')
EXTERNAL = ("dvui", "zlucide")


def module_imports(path: Path) -> set[str]:
    return {m for m in MODULE.findall(path.read_text(encoding="utf8")) if not m.endswith(".zig")}


class KitBoundaryTests(unittest.TestCase):
    def test_core_layers_import_only_std(self):
        for layer in ("core", "primitives", "components", "render"):
            for f in (KIT / layer).rglob("*.zig"):
                self.assertLessEqual(module_imports(f), {"std", "builtin"}, f.relative_to(ROOT))

    def test_dvui_layer_never_imports_external_engines(self):
        for f in (KIT / "dvui").glob("*.zig"):
            bad = {m for m in module_imports(f) if m == "zlucide" or m.startswith("zstack")}
            self.assertFalse(bad, f.relative_to(ROOT))

    def test_adapters_bridge_exactly_one_external_family(self):
        for f in (KIT / "adapters/zstack").glob("*.zig"):
            mods = module_imports(f) - {"std", "builtin"}
            self.assertTrue(all(m.startswith("zstack_") for m in mods), (f.name, mods))
        for f in (KIT / "adapters/zlucide").glob("*.zig"):
            self.assertLessEqual(module_imports(f) - {"std", "builtin"}, {"zlucide"}, f.name)

    def test_icon_port_lives_in_core_and_tokens_carry_the_provider(self):
        icon = (KIT / "core/icon.zig").read_text(encoding="utf8")
        self.assertIn("pub const Provider", icon)
        self.assertIn("icons: icon_port.Provider", (KIT / "core/tokens.zig").read_text(encoding="utf8"))

    def test_external_repos_are_siblings_not_vendored(self):
        for d in ("zstack", "zlucide", "framework/zstack", "framework/zlucide"):
            self.assertFalse((ROOT / d).exists(), d)
        build = (ROOT / "framework/build.zig").read_text(encoding="utf8")
        self.assertIn('"../../zstack"', build)
        self.assertNotIn("zstack-wasm-sdk", build.replace("Never includes zstack-wasm-sdk", ""))
        zon = (ROOT / "framework/build.zig.zon").read_text(encoding="utf8")
        self.assertRegex(zon, r'\.zlucide = \.\{ \.path = "\.\./\.\./zlucide", \.lazy = true \}')

    def test_sibling_zstack_never_imports_zevui_or_dvui(self):
        sibling = ROOT.parent / "zstack"
        if not sibling.is_dir():
            self.skipTest("../zstack not checked out")
        for f in sibling.rglob("*.zig"):
            if ".zig-cache" in f.parts:
                continue
            self.assertFalse(set(module_imports(f)) & {"dvui", "zevui"}, f)

    def test_registry_skips_adapters_and_marks_internal_layers(self):
        spec = importlib.util.spec_from_file_location("kit_registry", ROOT / "tools/kit_registry.py")
        mod = importlib.util.module_from_spec(spec)
        assert spec.loader
        spec.loader.exec_module(mod)
        self.assertIsNone(mod.item_id("adapters/zstack/form.zig"))
        self.assertTrue(mod.is_internal("kit-core-icon"))
        self.assertFalse(mod.is_internal("button"))

    def test_mutable_reports_are_ignored(self):
        ignore = (ROOT / ".gitignore").read_text(encoding="utf8")
        self.assertIn("tests/kit-isolation-results.txt", ignore)
        self.assertNotIn("tests/kit-isolation-results.txt", (ROOT / "tools/kit_isolation.py").read_text(encoding="utf8"))


if __name__ == "__main__":
    unittest.main()
