# Native UI kit — architecture

The kit turns Zevui's component layer into 86 shadcn-inspired components (66 general +
21 AI Elements, `message` shared) **without** a second installer, a web runtime or a new
design-token source.

```text
framework/src/ui/tokens.zig            existing Zevui Appearance (Graphite/Light/Contrast, accents, density)
        │
framework/src/ui/kit/core/             pure Zig: color, geometry, semantic tokens, style, motion, ports
  ├── zevui_bridge.zig                 Appearance ──► kit Tokens (single source of truth for appearance)
framework/src/ui/kit/primitives/       pure Zig state machines: list nav, selection, menu, modal, scroll, dates, tree…
framework/src/ui/kit/components/<category>/   86 component models (state, keyboard, layout/paint spec, tests)
framework/src/ui/kit/render/           backend-neutral display list + SVG backend (headless previews/benchmarks)
framework/src/ui/kit/dvui/             DVUI adapters (the only kit files that import `dvui`)
examples/ui-kit-gallery/               native DVUI/SDL3 gallery app (zig build ui-kit-gallery)
```

## Rules

- `core`, `primitives`, `components`, `render` never import DVUI, SDL3, ZData or app code
  (enforced by `tests/test_ui_kit.py`). They are unit-tested headlessly.
- Only `kit/dvui/*.zig` imports `dvui`. Adapters take `@src()` from the call site and an
  `id_extra` for loops; state is caller-owned (`*State`), never hidden in the adapter.
- Hexagonal boundary: models expose *specs* (paint, sizes, interactivity) and state
  transitions; adapters translate them to DVUI calls. Platform needs (clipboard, clock) are
  explicit ports in `core/ports.zig`, injected only where used.
- Feature slices: one file per component, grouped by category; composition is plain function
  calls (Card → Field → Input → ButtonGroup), not a runtime component tree.
- `root.zig` exposes `zevui.ui.kit` (models), `zevui.ui.kit_bridge` and `zevui.ui.kit_dvui`.
  Existing exports (`ui.tokens`, `ui.components`, `ui.calendar`, …) are unchanged.

## Allocation

Models are allocation-free value types unless an API takes an explicit allocator. Adapters
format numbers/labels into stack buffers. The display list uses a per-frame arena reset
with `retain_capacity`; the bundled benchmark measured 0 heap calls over 1000 warmed frames
for display-list construction (not for DVUI rendering, which was not measured).
