//! DVUI layout & navigation: Card, Separator, Aspect Ratio, Collapsible, Accordion, Tabs (pill/line),
//! Breadcrumb, Pagination, Sidebar, Scroll Area (DVUI grid), Resizable, Carousel, Direction, Menubar,
//! Navigation Menu, plus the shared menu panel used by Dropdown/Context menus.
const std = @import("std");
const dvui = @import("dvui");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const card_m = @import("../components/layout/card.zig");
const sep_m = @import("../components/layout/separator.zig");
const aspect_m = @import("../components/layout/aspect_ratio.zig");
const coll_m = @import("../components/layout/collapsible.zig");
const tabs_m = @import("../components/navigation/tabs.zig");
const crumb_m = @import("../components/navigation/breadcrumb.zig");
const page_m = @import("../components/navigation/pagination.zig");
const side_m = @import("../components/navigation/sidebar.zig");
const resize_m = @import("../components/layout/resizable.zig");
const car_m = @import("../components/layout/carousel.zig");
const dir_m = @import("../components/utilities/direction.zig");
const menubar_m = @import("../components/navigation/menubar.zig");
const navmenu_m = @import("../components/navigation/navigation_menu.zig");
const menu_m = @import("../primitives/menu.zig");
const actions = @import("actions.zig");
const Src = ui.Src;

// ------------------------------------------------------------------ Card / Separator / Aspect Ratio
/// Card surface with optional header. Caller draws the body and calls `deinit()` on the result.
pub fn card(src: Src, t: *const Tokens, id: usize, title: []const u8, description: []const u8, o: card_m.Options) ui.Box {
    const l = card_m.layout(t, o, .{});
    const p = ui.resolve(t, l.paint);
    const b = ui.col(src, t, id, .{ .fill = p.fill, .border = p.border orelse t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = l.radius, .pad = ui.Pad.all(l.padding.top), .margin = ui.Pad.all(4) });
    if (title.len > 0) ui.text(@src(), t, 0, title, t.colors.card_foreground, .heading, false);
    if (description.len > 0) ui.muted(@src(), t, 1, description, false);
    if (title.len > 0 or description.len > 0) ui.gap(@src(), t, 2, 1, l.section_gap * 0.5);
    return b;
}
/// Card footer row separated by a hairline.
pub fn cardFooter(src: Src, t: *const Tokens, id: usize) ui.Box {
    return ui.row(src, t, id, .{ .expand = .horizontal, .border = t.colors.border, .bw = .{ .t = 1 }, .pad = .{ .t = 8 }, .margin = .{ .t = 8 } });
}
pub fn separator(src: Src, t: *const Tokens, id: usize, o: sep_m.Options, length: f32) void {
    if (o.orientation == .horizontal)
        ui.rect(src, t, id, .{ .fill = sep_m.color(t), .min_h = 1, .min_w = length, .expand = if (length == 0) .horizontal else .none, .margin = .{ .l = o.inset, .t = 6, .b = 6 } })
    else
        ui.rect(src, t, id, .{ .fill = sep_m.color(t), .min_w = 1, .min_h = length, .margin = ui.Pad.xy(6, 0), .in_row = true });
}
/// Box enforcing `ratio` (w/h) at `width`; caller fills it and calls `deinit()`.
pub fn aspectRatio(src: Src, t: *const Tokens, id: usize, width: f32, ratio: f32, fill: ?Color) ui.Box {
    const r = aspect_m.fit(.{ .w = width, .h = width / @max(ratio, 0.01) }, ratio, .width);
    return ui.col(src, t, id, .{ .fill = fill, .radius = t.radius.lg, .min_w = r.w, .min_h = r.h, .pad = .{}, .border = t.colors.border });
}

// ------------------------------------------------------------------ Collapsible / Accordion
fn trigger(src: Src, t: *const Tokens, id: usize, open: bool, title: []const u8, underline: bool) bool {
    var r = ui.row(src, t, id, .{ .expand = .horizontal, .border = if (underline) t.colors.border else null, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(0, 2) });
    defer r.deinit();
    const hit = ui.ghost(@src(), t, 0, title, t.colors.foreground, true);
    ui.spacer(@src(), t, 1, .horizontal);
    // Chevron icon (TinyVG when zlucide is linked, Latin-1 fallback otherwise).
    const hit2 = ui.chevron(@src(), t, 2, open, "Toggle section");
    return hit or hit2;
}
pub fn collapsible(src: Src, t: *const Tokens, id: usize, s: *coll_m.State, title: []const u8) bool {
    if (trigger(src, t, id, s.isOpen(), title, false)) _ = s.trigger();
    return s.isOpen();
}
/// One accordion section over any `Accordion(N)` model; returns whether section `i` is open so the
/// caller draws its body right after.
pub fn accordionItem(src: Src, t: *const Tokens, id: usize, acc: anytype, i: usize, title: []const u8) bool {
    if (trigger(src, t, id, acc.isOpen(i), title, true)) acc.toggle(i);
    return acc.isOpen(i);
}

// ------------------------------------------------------------------ Tabs / Breadcrumb / Pagination
pub fn tabs(src: Src, t: *const Tokens, id: usize, s: *tabs_m.State, labels: []const []const u8, variant: tabs_m.Variant, disabled: ?[]const bool) bool {
    var changed = false;
    if (variant == .line) {
        var r = ui.row(src, t, id, .{ .border = t.colors.border, .bw = .{ .b = 1 }, .pad = .{} });
        defer r.deinit();
        for (labels, 0..) |l, i| {
            const active = s.active == i;
            const off = if (disabled) |d| i < d.len and d[i] else false;
            var c = ui.col(@src(), t, i, .{ .pad = .{}, .in_row = true });
            defer c.deinit();
            if (off) {
                ui.text(@src(), t, 0, l, ui.dim(t, t.colors.muted_foreground, 0.5), .body, false);
            } else if (ui.button(@src(), t, 0, l, .{ .text = if (active) t.colors.foreground else t.colors.muted_foreground, .pad = ui.Pad.xy(10, 4), .in_row = false })) changed = s.select(i, disabled) or changed;
            ui.rect(@src(), t, 1, .{ .fill = if (active) t.colors.primary else null, .min_h = 2, .expand = .horizontal });
        }
        return changed;
    }
    var r = ui.row(src, t, id, .{ .fill = t.colors.muted, .radius = t.radius.lg, .pad = ui.Pad.all(3) });
    defer r.deinit();
    for (labels, 0..) |l, i| {
        const active = s.active == i;
        const off = if (disabled) |d| i < d.len and d[i] else false;
        if (off) {
            ui.text(@src(), t, i, l, ui.dim(t, t.colors.muted_foreground, 0.5), .body, true);
        } else if (ui.button(@src(), t, i, l, .{ .fill = if (active) t.colors.background else null, .text = if (active) t.colors.foreground else t.colors.muted_foreground, .border = if (active) t.colors.border else null, .radius = t.radius.md, .pad = ui.Pad.xy(10, 3) })) changed = s.select(i, disabled) or changed;
    }
    return changed;
}
/// Auto-collapsing breadcrumb; returns the clicked crumb (never the current/last one).
pub fn breadcrumb(src: Src, t: *const Tokens, id: usize, crumbs: []const []const u8, max_visible: usize) ?usize {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    var buf: [32]crumb_m.Shown = undefined;
    var clicked: ?usize = null;
    for (crumb_m.collapse(crumbs.len, max_visible, 1, &buf), 0..) |s, k| {
        if (k > 0) ui.text(@src(), t, 1000 + k, "/", ui.dim(t, t.colors.muted_foreground, 0.7), .body, true);
        switch (s) {
            .ellipsis => ui.muted(@src(), t, k, "...", true),
            .crumb => |i| if (i + 1 == crumbs.len) {
                ui.text(@src(), t, k, crumbs[i], t.colors.foreground, .body, true);
            } else if (ui.ghost(@src(), t, k, crumbs[i], t.colors.muted_foreground, true)) {
                clicked = i;
            },
        }
    }
    return clicked;
}
pub fn pagination(src: Src, t: *const Tokens, id: usize, s: *page_m.State) bool {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    const before = s.page;
    if (actions.button(@src(), t, 0, "< Previous", .{ .variant = .ghost, .size = .sm, .disabled = !s.hasPrev() }, true)) s.prev();
    var buf: [9]page_m.Item = undefined;
    for (page_m.items(s.page, s.pages(), 1, &buf), 0..) |it, k| switch (it) {
        .ellipsis => ui.muted(@src(), t, 10 + k, "...", true),
        .page => |p| {
            var nb: [12]u8 = undefined;
            const active = p == s.page;
            if (ui.button(@src(), t, 10 + k, ui.fmt(&nb, "{d}", .{p + 1}), .{ .fill = if (active) t.colors.background else null, .text = t.colors.foreground, .border = if (active) t.colors.input else null, .radius = t.radius.md, .min_w = 16, .pad = ui.Pad.xy(8, 3) })) {
                s.page = p;
                s.clamp();
            }
        },
    };
    if (actions.button(@src(), t, 1, "Next >", .{ .variant = .ghost, .size = .sm, .disabled = !s.hasNext() }, true)) s.next();
    return s.page != before;
}

// ------------------------------------------------------------------ Sidebar
pub const SidebarItem = struct { label: []const u8, id: u32, group: u6 = 0, badge: ?[]const u8 = null };
/// Collapsible navigation rail with grouped sections. Returns the id of the item clicked.
/// `dt_us` advances the collapse animation; `window_w` drives the mobile breakpoint.
pub fn sidebar(src: Src, t: *const Tokens, id: usize, s: *side_m.State, o: side_m.Options, groups: []const []const u8, items: []const SidebarItem, window_w: f32, dt_us: u64) ?u32 {
    s.anim.advance(dt_us);
    const w = @max(s.width(o, window_w), o.icon_width);
    var c = ui.col(src, t, id, .{ .fill = t.colors.card, .border = t.colors.border, .bw = .{ .r = 1 }, .min_w = w, .expand = .vertical, .pad = ui.Pad.all(8) });
    defer c.deinit();
    var clicked: ?u32 = null;
    if (ui.iconButton(@src(), t, 0, .panel_left, if (s.showLabels()) "Collapse sidebar" else "Expand sidebar", t.colors.muted_foreground, false)) s.toggle(o, window_w);
    for (groups, 0..) |g, gi| {
        const gid: u6 = @intCast(gi);
        if (s.showLabels()) {
            if (ui.ghost(@src(), t, 100 + gi, g, t.colors.muted_foreground, false)) s.toggleGroup(gid);
        } else ui.hline(@src(), t, 100 + gi, t.colors.border);
        if (!s.groupOpen(gid)) continue;
        for (items, 0..) |it, k| {
            if (it.group != gid) continue;
            const active = s.active != null and s.active.? == it.id;
            var r = ui.row(@src(), t, 1000 + k, .{ .fill = if (active) t.colors.accent else null, .radius = t.radius.md, .expand = .horizontal, .pad = ui.Pad.xy(2, 0) });
            defer r.deinit();
            if (active) ui.rect(@src(), t, 0, .{ .fill = t.colors.primary, .min_w = 2, .min_h = 16, .radius = 1, .in_row = true });
            const lab = if (s.showLabels()) it.label else it.label[0..@min(2, it.label.len)];
            if (ui.ghost(@src(), t, 1, lab, if (active) t.colors.accent_foreground else t.colors.foreground, true)) {
                s.active = it.id;
                clicked = it.id;
            }
            if (s.showLabels()) if (it.badge) |b| {
                ui.spacer(@src(), t, 2, .horizontal);
                ui.muted(@src(), t, 3, b, true);
            };
        }
    }
    return clicked;
}

// ------------------------------------------------------------------ Scroll Area (DVUI grid)
/// Scrollable viewport backed by DVUI's grid (the same scroller CSV Explorer uses): only visible rows
/// are laid out. `drawRow(ctx, i)` draws row i inside its cell.
pub fn scrollArea(src: Src, t: *const Tokens, id: usize, rows: usize, height: f32, width: f32, ctx: anytype, comptime drawRow: fn (@TypeOf(ctx), usize) void) void {
    var g = dvui.grid(src, .{ .rows = rows, .scroll_opts = .{ .horizontal = .auto } }, ui.opts(t, id, .{ .min_h = height, .min_w = width, .border = t.colors.border, .radius = t.radius.lg, .fill = t.colors.background }));
    defer g.deinit();
    const first, const last = g.rowsVisible();
    for (first..@min(last, rows)) |i| {
        var cell = g.cell(.{ .col = 0, .row = i }, ui.opts(t, 0, .{ .pad = ui.Pad.xy(10, 3), .min_w = width - 24 }));
        defer cell.deinit();
        drawRow(ctx, i);
    }
}

// ------------------------------------------------------------------ Resizable / Carousel / Direction
/// Two-or-more panel split; handles step the model by 5% (`keyStep`), sizes are % of `total_w`.
pub fn resizable(src: Src, t: *const Tokens, id: usize, group: anytype, total_w: f32, height: f32, ctx: anytype, comptime drawPanel: fn (@TypeOf(ctx), usize) void) void {
    var r = ui.row(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = .{} });
    defer r.deinit();
    for (group.panels, 0..) |p, i| {
        if (i > 0) {
            var h = ui.col(@src(), t, 100 + i, .{ .fill = t.colors.muted, .min_h = height, .pad = .{}, .border = t.colors.border, .bw = .{ .l = 1, .r = 1 } });
            defer h.deinit();
            if (ui.iconButton(@src(), t, 0, .chevron_left, "Shrink panel", t.colors.muted_foreground, false)) group.keyStep(i - 1, -5);
            if (ui.iconButton(@src(), t, 1, .chevron_right, "Grow panel", t.colors.muted_foreground, false)) group.keyStep(i - 1, 5);
        }
        var c = ui.col(@src(), t, i, .{ .min_w = @max(0, total_w * p.size / 100 - 12), .min_h = height, .pad = ui.Pad.all(8) });
        defer c.deinit();
        drawPanel(ctx, i);
    }
}
pub fn carousel(src: Src, t: *const Tokens, id: usize, s: *car_m.State, o: car_m.Options, width: f32, height: f32, ctx: anytype, comptime drawSlide: fn (@TypeOf(ctx), usize) void) void {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    {
        var r = ui.row(@src(), t, 0, .{});
        defer r.deinit();
        if (actions.button(@src(), t, 0, "<", .{ .variant = .outline, .size = .icon_sm, .aria_label = "Previous slide", .disabled = !s.canPrev(o) }, true)) s.prev(o);
        {
            var v = ui.col(@src(), t, 1, .{ .min_w = width, .min_h = height, .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(10), .fill = t.colors.card, .in_row = true });
            defer v.deinit();
            drawSlide(ctx, s.index);
        }
        if (actions.button(@src(), t, 2, ">", .{ .variant = .outline, .size = .icon_sm, .aria_label = "Next slide", .disabled = !s.canNext(o) }, true)) s.next(o);
    }
    var dots = ui.row(@src(), t, 1, .{ .margin = .{ .l = 40, .t = 4 } });
    defer dots.deinit();
    for (0..car_m.State.maxIndex(o) + 1) |i| {
        if (ui.button(@src(), t, i, "", .{ .fill = if (i == s.index) t.colors.primary else t.colors.secondary, .text = t.colors.primary, .radius = 4, .pad = .{}, .min_w = if (i == s.index) 16 else 8, .min_h = 8 })) s.goTo(o, i);
    }
}
/// Lays out `n` items in a row following the reading direction (RTL mirrors the order).
pub fn directionRow(src: Src, t: *const Tokens, id: usize, d: dir_m.Dir, n: usize, ctx: anytype, comptime drawItem: fn (@TypeOf(ctx), usize) void) void {
    var r = ui.row(src, t, id, .{ .expand = .horizontal });
    defer r.deinit();
    if (d == .rtl) ui.spacer(@src(), t, 0, .horizontal);
    for (0..n) |k| drawItem(ctx, if (d == .rtl) n - 1 - k else k);
}

// ------------------------------------------------------------------ Menus
/// Menu panel shared by Menubar, Dropdown and Context menus. `checked` is caller-owned (per item).
pub fn menuPanel(src: Src, t: *const Tokens, id: usize, items: []const menu_m.Item, checked: []bool, min_w: f32) ?menu_m.Event {
    var p = ui.col(src, t, id, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.all(4), .min_w = min_w, .margin = .{ .t = 2 } });
    defer p.deinit();
    var ev: ?menu_m.Event = null;
    for (items, 0..) |it, i| {
        switch (it.kind) {
            .separator => {
                ui.hline(@src(), t, i, t.colors.border);
                continue;
            },
            .label => {
                ui.text(@src(), t, i, it.label, t.colors.muted_foreground, .body, false);
                continue;
            },
            else => {},
        }
        var r = ui.row(@src(), t, i, .{ .expand = .horizontal, .radius = t.radius.sm, .pad = ui.Pad.xy(2, 0) });
        defer r.deinit();
        const on = i < checked.len and checked[i];
        if (it.kind == .checkbox or it.kind == .radio) {
            ui.rect(@src(), t, 0, .{ .fill = if (on) t.colors.primary else null, .border = t.colors.input, .radius = if (it.kind == .radio) 5 else 2, .min_w = 10, .min_h = 10, .in_row = true, .margin = ui.Pad.xy(3, 0) });
        } else ui.gap(@src(), t, 0, 16, 1);
        const fg = if (it.disabled) ui.dim(t, t.colors.foreground, 0.45) else if (it.destructive) t.colors.destructive else t.colors.popover_foreground;
        if (it.disabled) {
            ui.text(@src(), t, 1, it.label, fg, .body, true);
        } else if (ui.ghost(@src(), t, 1, it.label, fg, true)) {
            switch (it.kind) {
                .checkbox => {
                    if (i < checked.len) checked[i] = !checked[i];
                    ev = .{ .toggled = .{ .index = i, .checked = i < checked.len and checked[i] } };
                },
                .radio => {
                    for (items, 0..) |o2, j| if (o2.kind == .radio and o2.group == it.group and j < checked.len) {
                        checked[j] = j == i;
                    };
                    ev = .{ .radio = .{ .index = i, .group = it.group } };
                },
                .submenu => ev = .{ .open_submenu = i },
                else => ev = .{ .activated = i },
            }
        }
        ui.spacer(@src(), t, 2, .horizontal);
        if (it.shortcut.len > 0) ui.muted(@src(), t, 3, it.shortcut, true);
        if (it.kind == .submenu) ui.icon(@src(), t, 4, .chevron_right, .xs, t.colors.muted_foreground, true);
    }
    return ev;
}
pub fn menubar(src: Src, t: *const Tokens, id: usize, s: *menubar_m.State, titles: []const []const u8, menus: []const []const menu_m.Item, checked: [][]bool) ?menu_m.Event {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    {
        var r = ui.row(@src(), t, 0, .{ .border = t.colors.border, .radius = t.radius.md, .pad = ui.Pad.all(2), .fill = t.colors.background });
        defer r.deinit();
        for (titles, 0..) |title, i| {
            const open = s.open != null and s.open.? == i;
            if (ui.button(@src(), t, i, title, .{ .fill = if (open) t.colors.accent else null, .text = t.colors.foreground, .radius = t.radius.sm, .pad = ui.Pad.xy(10, 3) })) s.clickTrigger(i);
        }
    }
    const open = s.open orelse return null;
    var r = ui.row(@src(), t, 1, .{ .pad = .{} });
    defer r.deinit();
    ui.gap(@src(), t, 0, 70 * @as(f32, @floatFromInt(open)), 1);
    const ev = menuPanel(@src(), t, 1, menus[open], checked[open], 200);
    if (ev) |e| if (e != .toggled and e != .radio) {
        s.open = null;
    };
    return ev;
}
/// Top-level navigation with hover intent (real pointer hover). Returns the item whose panel is open
/// so the caller draws the panel content inside the returned frame directly below.
pub fn navigationMenu(src: Src, t: *const Tokens, id: usize, s: *navmenu_m.State, items: []const navmenu_m.Item, now_ms: u64) ?usize {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var hot: ?usize = null;
    {
        var r = ui.row(@src(), t, 0, .{});
        defer r.deinit();
        for (items, 0..) |it, i| {
            var b = ui.row(@src(), t, i, .{ .radius = t.radius.md, .fill = if (s.current == i) t.colors.accent else null, .pad = .{}, .in_row = true });
            if (ui.hovered(&b)) hot = i;
            var lb: [64]u8 = undefined;
            if (ui.ghost(@src(), t, 0, ui.fmt(&lb, "{s}", .{it.label}), if (it.active) t.colors.primary else t.colors.foreground, true)) s.clickTrigger(i);
            if (it.has_panel) ui.icon(@src(), t, 1, .chevron_down, .xs, t.colors.muted_foreground, true);
            b.deinit();
        }
    }
    s.update(items, hot, false, now_ms);
    return s.current;
}
/// Panel frame for the navigation menu's open item (call when `navigationMenu` returns non-null).
pub fn navigationPanel(src: Src, t: *const Tokens, id: usize) ui.Box {
    return ui.col(src, t, id, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.all(10), .margin = .{ .t = 2 } });
}
