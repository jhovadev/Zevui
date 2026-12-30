# Kit testing gates

| Gate | Command | What it proves |
|---|---|---|
| Models + bridge | `cd framework && zig build test` | Unit tests of 86 components, 13 primitives, core, render; bridge legibility for 3 modes × 5 accents × 2 densities |
| DVUI contract | `cd framework && zig build dvui-contract` | Existing DVUI adapters (known to build against pinned DVUI) compile against the contract; kit adapters compile **and run** for every appearance/variant |
| Gallery contract | see `just kit-check` | The gallery frame runs all pages × appearances against the contract |
| Composition | `zig test … examples/ui-kit/compose.zig` | Dialog/Field/Input/ButtonGroup, Chat/Scroller/PromptInput, DatePicker/Calendar/Popover, DataTable/Pagination/Selection |
| Registry | `python3 tools/kit_registry.py check`, `python3 tools/components.py verify` | Manifests current; deps exist, acyclic, and cover every relative `@import` |
| Isolation | `just kit-isolation` | Each of 116 kit items installed alone with the **native Zig CLI** into an empty project compiles and passes its tests |
| CLI | `cd packages/zevui-cli && zig build test` | Bundle hashes, path safety, dependency order with shared items |

**Limit:** the contract checks API *shape*, not rendering or input semantics. Visual and
interaction verification needs `just ui-kit-gallery` in a graphical session with the pinned
DVUI fetched. The report is written to `zig-out/kit-isolation-results.txt` (ignored build output, never committed).
