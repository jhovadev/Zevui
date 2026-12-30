# F10 native UI kit — integration report

Source: text export `kawaiibin_qXIFRPNQ.txt` (228 files) of the Zevui monorepo, reconstructed
and verified against its per-file SHA-256 (2 files differed only by a trailing newline).

## Baseline before changes
- `tools/components.py verify`, `build-registry.mjs --check`: pass (8 items).
- `framework zig build test`, `zevui-cli zig build test`: pass.
- `python3 -m unittest discover -s tests`: 120 tests, 5 failures + 3 errors, all caused by files
  absent from the text export (binary `zevui.png`, `packages/zevui-cli/bin/zevui.mjs`,
  `registry/dist/metadata-0.17.json`). They fail identically after the change.

## After changes (Zig 0.17.1, Linux x86_64)
| Gate | Result |
|---|---|
| `framework: zig build test` (Debug and ReleaseSafe) | 130/130 |
| `framework: zig build dvui-contract` | pass (existing adapters + kit adapters) |
| Gallery contract (4 pages × 3 modes × 2 densities, rotating accents) | pass |
| Composition tests | 4/4 |
| `packages/zevui-cli: zig build test -Doptimize=ReleaseSafe` | 2/2 |
| `kit_registry.py check`, `components.py verify`, `build-registry.mjs --check`, `kit_docs.py --check` | pass (124 items) |
| `kit_isolation.py` (native CLI install of each kit item + `zig test`) | 116/116 |
| Python suite | 128 tests; the same 8 baseline failures, no new ones |
| CLI end-to-end: `init`, `list`, `add --dry-run`, `add button card input dialog`, `doctor`, edit → `doctor` fails, `update` refuses | as expected |

## Not verified here
- No network access to the pinned DVUI, so neither `zig build ui-kit-gallery` nor any real
  window was run. Adapters were checked against `framework/testing/dvui_contract/dvui.zig`,
  whose fidelity is shown by compiling Zevui's existing DVUI adapters against it.
- 68 of 86 components have a model but no DVUI adapter yet (see `docs/component-api.md`).
- Keyboard focus/navigation in adapters relies on DVUI defaults; models implement the
  keyboard state machines, but no adapter forwards key events yet.
- `zig fmt --check` reports pre-existing files (e.g. `framework/src/ui/tokens.zig`, `build.zig`)
  that the repository keeps in compact style; new files are `zig fmt` clean and old files were
  not reformatted.
