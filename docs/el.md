# `el` — GPUI-style declarative views on DVUI

ZevUI ships a small declarative layer, `zevui.ui.kit_dvui.el`, inspired by
[GPUI](https://gpui.rs)'s `div().flex().child(..)` API. It is **not** JSX and not a
retained-mode tree: Zig has no macros or closures, so a view is a comptime-shaped
tuple of plain stack values rebuilt every frame and rendered through DVUI's
immediate-mode widgets. No allocator, no hidden global state, no idle redraws.

```zig
const el = zevui.ui.kit_dvui.el;
const cls = el.cls;

pub const Counter = struct {
    count: i32 = 0,

    pub fn inc(self: *Counter, cx: *el.Cx(Counter)) void {
        self.count += 1;
        cx.notify(); // one dvui.refresh; nothing redraws while idle
    }

    pub fn render(self: *Counter, cx: *el.Cx(Counter)) void {
        cx.render(el.div(cls("flex flex-col gap-4 size-full items-center justify-center"), .{
            el.textf("{d}", .{self.count}).style(cls("text-3xl")),
            el.button("+", cls("px-4 py-2 bg-secondary hover:bg-muted rounded-md"), Counter.inc).key("inc"),
        }));
    }
};

// frame():
_ = el.mount(Counter, &counter, &tokens, 1);
```

Full example: `examples/el-counter/` (`zig build el-counter`; headless tests: `cd framework && zig build el-contract`).

## GPUI → `el` mapping

| GPUI (Rust) | ZevUI `el` (Zig) |
|---|---|
| `impl Render for V` | `pub fn render(self: *V, cx: *el.Cx(V)) void` |
| `div().flex().gap_2()` | `el.div(Sx.init().flex().gap(2), .{..})` or `el.div(cls("flex gap-2"), .{..})` |
| `.child("text")`, `format!(..)` | `"text"`, `el.textf("{d}", .{n})` |
| `.id("x").on_click(cx.listener(..))` | `el.button(label, sx, V.handler).key("x")` |
| `.hover(\|s\| s.bg(..))` | `.hoverBg(.muted)` / `"hover:bg-muted"` |
| `cx.notify()` | `cx.notify()` |
| conditional / iterator children | `el.when(cond, node)`, `el.each(T, items, f)` |
| `rgb(0x1e1e2e)` | `.bgRgb(0x1e1e2e)` / `"bg-[#1e1e2e]"` — prefer theme roles (`bg-surface`) |

## Styling: `Sx` and `cls`

`Sx` (in `kit/core/sx.zig`, zero DVUI dependency) holds layout and paint as data.
Colors are **theme roles** (`canvas surface elevated popover fg muted muted-foreground
primary secondary accent destructive border border-subtle focus success warning danger
info` …) resolved against the active `Tokens`, so dark/light/accent switching is free.

`cls("...")` parses Tailwind-like utilities **at compile time** — an unknown utility is
a compile error, and the result is a constant. Supported: `flex flex-row flex-col
gap-N p-N px-N py-N m-N min-w-N min-h-N size-full w-full h-full items-{start,center,end}
justify-{start,center,end} bg-ROLE bg-[#rrggbb] hover:bg-ROLE active:bg-ROLE border
border-N border-ROLE rounded rounded-{none,sm,md,lg,xl,full} text-{sm,base,lg,xl,2xl,3xl}
text-ROLE text-[#rrggbb] disabled`. Spacing uses the 4px grid (`gap-4` = 16px).

## Semantics and limits

- Children inherit text color, size and `disabled` from their parent, like GPUI.
- IDs: frame-order sequence by default; use `.key("..")` on buttons/divs whose position
  can change (lists, conditionals before them).
- `gap` and `justify-*` are emitted as spacer boxes (DVUI boxes have no native gap).
- Hover/press fills are applied only when the linked DVUI `Options` exposes
  `color_fill_hover` / `color_fill_press` (checked at comptime).
- Clickable elements are `el.button` / `el.iconButton` (label mandatory); arbitrary
  clickable `div`s, focus handles, actions/key contexts and async tasks from GPUI are not
  modelled — use the `zstack` hotkeys adapter and existing kit widgets for those.
- Verified headlessly against the DVUI contract shim (duplicate IDs, balanced boxes,
  Latin-1 glyphs, icon labels). A native SDL3 window was not run in CI for this layer.
