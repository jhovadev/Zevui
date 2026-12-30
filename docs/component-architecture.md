# Native UI kit — architecture

ZevUI is the design-system and rendering layer. Headless engines come from the external
**ZStack** workspace and vector icons from the external **ZLucide** package. Both live in
sibling checkouts and are never copied into this repository.

```text
workspace/
├── zevui/      this repo  (tokens, motion, layout/overlay systems, primitives, DVUI adapters, CLI, docs)
├── zstack/     headless state, pacing, hotkeys, forms, virtualization, tables, charts, query/db, harness
└── zlucide/    Lucide icons as TinyVG blobs + opt-in catalog/lookup
```

## Hexagonal boundary (one-way)

```mermaid
flowchart LR
  subgraph zevui[zevui/framework/src/ui/kit]
    core[core: tokens, color, geometry, motion, style, ports, icon port]
    prim[primitives + components: pure Zig models]
    render[render: display list, SVG]
    azs[adapters/zstack]
    azl[adapters/zlucide]
    dv[dvui: DVUI adapters]
  end
  zs[(../zstack/zstack-*)]
  zl[(../zlucide)]
  dvui[(DVUI + SDL3)]
  prim --> core
  render --> core
  dv --> core & prim & render
  azs --> core & render
  azs --> zs
  azl --> core & render
  azl --> zl
  dv --> dvui
```

| Layer | May import | Must never import |
|---|---|---|
| `kit/core`, `kit/primitives`, `kit/components`, `kit/render` | `std` and each other | `dvui`, `zstack_*`, `zlucide` |
| `kit/dvui` | kit layers, `dvui` | `zstack_*`, `zlucide` (icons arrive through `Tokens.icons`) |
| `kit/adapters/zstack` | kit core/render, `zstack_*` | `dvui`, `zlucide` |
| `kit/adapters/zlucide` | kit core/render, `zlucide` | `dvui`, `zstack_*` |
| `../zstack`, `../zlucide` | themselves | `zevui`, `dvui` |

`tests/test_kit_boundaries.py` enforces this table.

The icon port is `kit/core/icon.zig` (`IconId`, `Size`, `Tone`, `Provider`, accessibility
rules). The composition root injects a provider: `tokens.icons = zevui.iconProvider()`.
With ZLucide disabled the provider is `Provider.none` and every icon renders its Latin-1
fallback text, so DVUI's default font can draw it.

## Ownership

| Responsibility | Owner | Bridge |
|---|---|---|
| Design tokens, surfaces, typography roles, motion, density | ZevUI `kit/core` | — |
| Overlay stack, focus, placement, menus, list navigation | ZevUI `kit/primitives` | — |
| Reactive store → redraw invalidation (0 idle redraws) | `zstack-store` | `adapters/zstack/runtime.zig` |
| Debounce, throttle, hover intent | `zstack-pacer` | `adapters/zstack/pacer.zig` |
| Hotkey scopes, sequences, keycap labels | `zstack-hotkeys` | `adapters/zstack/hotkeys.zig` |
| Form state and validation | `zstack-form` | `adapters/zstack/form.zig` |
| Virtual lists | `zstack-virtual` | `adapters/zstack/virtual_list.zig` |
| Data table + virtual rows | `zstack-table`, `zstack-table-virtual` | `adapters/zstack/data_table.zig` |
| Chart scenes + quadtree hit-testing | `zstack-charts` | `adapters/zstack/charts.zig` |
| Async data states (opt-in) | `zstack-query`, `zstack-db*` | `adapters/zstack/data_binding.zig`, `data_query.zig` |
| Deterministic test infrastructure | `zstack-foundation`, `zstack-harness` | adapter tests |
| Icon vectors | ZLucide | `adapters/zlucide/{root,paths,browser}.zig` |

The kit's own `primitives/` stay the zero-dependency implementations used when
`enable_zstack=false`. They cover UI interaction state (focus, menus, selection,
typeahead), not the engines above, so there aren't two divergent engines doing the same job.

## Build flags

| Flag (framework or root build) | Default | Effect |
|---|---|---|
| `-Denable_zstack` | `true` | Builds the ZStack UI engines straight from `../zstack` sources (foundation, store, pacer-lite, hotkeys, form, virtual, table, table-virtual, charts). Never links `zstack-wasm-sdk` or `zstack-charts-renderers`. |
| `-Denable_zstack_data` | `false` | Also builds `zstack-query`, `zstack-db`, `zstack-db-ivm` for `data_binding`. |
| `-Dzstack-path=<dir>` | `../zstack` from the repo root | Where to find the ZStack workspace. |
| `-Denable_zlucide` | `true` | Fetches the lazy `zlucide` path dependency (`framework/build.zig.zon` → `../../zlucide`). |

| Build | Command | Contents |
|---|---|---|
| Default | `cd framework && zig build test` | core + DVUI contract + kit + ZStack + ZLucide adapters |
| Minimal | `... -Denable_zstack=false -Denable_zlucide=false` | core + DVUI contract + kit, text-icon fallbacks |
| Adapter matrix | `just adapters` | each flag on/off |
| Gallery (headless) | `just gallery-check` | every gallery/workbench page against the DVUI contract |

### ZLucide size discipline

`adapters/zlucide/root.zig` resolves icons with `@field(lucide.icons, @tagName(id))` for
the 45 semantic `IconId`s only, so dead-code elimination drops the other ~2.5k icons. Only
`adapters/zlucide/browser.zig` (icon pickers, the gallery browser) references
`catalog`/`lookup`, which embeds the whole set. Measure with `just size`.

## Rules

- Models expose *specs* and state transitions; adapters translate them. Adapters take
  `@src()` from the call site and an `id_extra` for loops; state is caller-owned.
- Adapters that store self-pointers (`UiRuntime`, `DataTable`, pacer wrappers,
  `KeyboardEngine`) are initialised in place: `var x: T = undefined; try x.init(...)`.
- Tests use `std.testing.allocator` or `zstack-harness`'s `CountingAllocator`, and
  `VirtualScheduler` for every timer: no wall-clock sleeps.

## Allocation

Models are allocation-free value types unless an API takes an explicit allocator. The
display list uses a per-frame arena reset with `retain_capacity`. The virtual list and the
10k-row table keep **constant live heap** while scrolling after warm-up (asserted with
`CountingAllocator` in their tests). DVUI rendering itself isn't measured here.
