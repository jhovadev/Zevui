"""Native UI kit contracts: catalog completeness, generated manifests, dependency closures."""
from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("zevui_components_kit", ROOT / "tools/components.py")
components = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(components)

GENERAL = """accordion alert alert-dialog aspect-ratio attachment avatar badge breadcrumb bubble button button-group
calendar card carousel chart checkbox code-block collapsible combobox command context-menu data-table date-picker
dialog direction drawer dropdown-menu empty field hover-card input input-group input-otp item kbd label marker menubar
message message-scroller native-select navigation-menu pagination popover progress questionnaire radio-group resizable
scroll-area select separator sheet sidebar skeleton slider spinner switch table tabs textarea toast toggle toggle-group
tooltip trace typography""".split()
AI = """chain-of-thought chat checkpoint confirmation context file-tree inline-citation message model-selector plan
prompt-input queue reasoning sources stack-trace subagent suggestion task terminal test-results tool""".split()
LEGACY = {"action", "calendar", "checkbox", "heatmap", "input", "progress", "separator", "tokens"}


def kit_id(name: str) -> str:
    return f"kit-{name}" if name in LEGACY else name


class UiKitTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifests = components.read_registry()
        cls.by_id = {m["id"]: m for m in cls.manifests}

    def test_reference_catalog_is_66_plus_21_with_message_shared(self):
        self.assertEqual(len(GENERAL), 66)
        self.assertEqual(len(AI), 21)
        self.assertEqual(len(set(GENERAL) | set(AI)), 86)

    def test_every_component_has_exactly_one_generated_manifest(self):
        kit = [m for m in self.manifests if m.get("source") == "native-ui-kit" and "/components/" in m["files"][0]["source"]]
        self.assertEqual(sorted(m["id"] for m in kit), sorted(kit_id(n) for n in set(GENERAL) | set(AI)))
        for name in AI:
            self.assertIn("AI Elements", self.by_id[kit_id(name)]["category"], name)
        for m in kit:
            self.assertEqual(m["zig"], "0.17.1")
            self.assertEqual(m["status"], "experimental")
            self.assertTrue(m["description"] and m["usage"])

    def test_legacy_manifests_are_untouched_and_not_generated(self):
        for cid in LEGACY:
            self.assertNotIn("source", self.by_id[cid])

    def test_generated_manifests_are_current(self):
        r = subprocess.run([sys.executable, str(ROOT / "tools/kit_registry.py"), "check"], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_dependency_closures_are_acyclic_and_cover_imports(self):
        components.validate_dependencies(self.manifests)
        chain = [m["id"] for m in components.closure(self.manifests, "chat")]
        self.assertEqual(chain[-1], "chat")
        self.assertEqual(len(chain), len(set(chain)))
        self.assertIn("message", chain)
        self.assertIn("message-scroller", chain)
        self.assertIn("prompt-input", chain)

    def test_python_add_installs_closure_once_and_locks_each_item(self):
        with tempfile.TemporaryDirectory() as tmp:
            project = Path(tmp)
            (project / "src").mkdir()
            for cid in ("dialog", "alert-dialog"):
                r = subprocess.run([sys.executable, str(ROOT / "tools/components.py"), "add", cid, "--project", str(project)], capture_output=True, text=True)
                self.assertEqual(r.returncode, 0, r.stderr)
            lock = json.loads((project / ".zevui/components.lock.json").read_text())
            for cid in ("dialog", "alert-dialog", "kit-primitive-modal", "kit-core-tokens"):
                self.assertIn(cid, lock["components"])
                self.assertEqual(components.status(self.by_id[cid], project), "clean")

    def test_adapters_are_dvui_only_and_contract_is_not_shipped(self):
        adapters = [m for m in self.manifests if m["category"] == "DVUI Adapters"]
        self.assertGreaterEqual(len(adapters), 7)
        shipped = {f["source"] for m in self.manifests for f in m["files"]}
        self.assertFalse(any("testing/" in s or "contract" in s for s in shipped))
        for m in self.manifests:
            if m.get("source") == "native-ui-kit" and m["category"] != "DVUI Adapters":
                src = (ROOT / m["files"][0]["source"]).read_text()
                self.assertNotIn('@import("dvui")', src, m["id"])

    def test_gallery_is_a_native_dvui_app_step(self):
        build = (ROOT / "build.zig").read_text()
        self.assertIn('"examples/ui-kit-gallery/main.zig"', build)
        self.assertIn('b.step("ui-kit-gallery"', build)
        main = (ROOT / "examples/ui-kit-gallery/main.zig").read_text()
        self.assertIn("dvui.App", main)


if __name__ == "__main__":
    unittest.main()
