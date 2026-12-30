//! DVUI overlays: Dialog, Alert Dialog, Sheet, Drawer, Popover, Tooltip, Hover Card, Dropdown Menu,
//! Context Menu, Command. Modal surfaces render as a *layer* that replaces the host area with a
//! dimmed backdrop + panel (the page under a modal is not interactive, as with a real modal);
//! Tooltip uses DVUI's native floating tooltip; popovers/menus attach directly below their trigger.
const std = @import("std");
const dvui = @import("dvui");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const g = @import("../core/geometry.zig");
const dialog_m = @import("../components/overlays/dialog.zig");
const alert_m = @import("../components/overlays/alert_dialog.zig");
const sheet_m = @import("../components/overlays/sheet.zig");
const drawer_m = @import("../components/overlays/drawer.zig");
const popover_m = @import("../components/overlays/popover.zig");
const hover_m = @import("../components/overlays/hover_card.zig");
const dropdown_m = @import("../components/overlays/dropdown_menu.zig");
const context_m = @import("../components/overlays/context_menu.zig");
const command_m = @import("../components/navigation/command.zig");
const menu_m = @import("../primitives/menu.zig");
const nav = @import("navigation.zig");
const actions = @import("actions.zig");
const Src = ui.Src;

/// Boxes opened by a modal layer; call `end()` exactly once (use `defer`).
pub const Layer = struct {
    boxes: [4]ui.Box = undefined,
    n: usize = 0,
    t: *const Tokens,
    pub fn end(l: *Layer) void {
        while (l.n > 0) {
            l.n -= 1;
            if (l.n == 1 or l.n == 0) ui.spacer(@src(), l.t, 900 + l.n, if (l.n == 1) .horizontal else .vertical);
            l.boxes[l.n].deinit();
        }
    }
};
fn panelStyle(t: *const Tokens, min_w: f32) ui.Style {
    return .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.lg, .pad = ui.Pad.all(16), .min_w = min_w };
}
/// Centered panel over a dimmed backdrop that fills the host area.
fn centered(src: Src, t: *const Tokens, id: usize, min_w: f32) Layer {
    var l = Layer{ .t = t };
    l.boxes[0] = ui.col(src, t, id, .{ .fill = t.colors.overlay, .expand = .both, .pad = .{} });
    ui.spacer(@src(), t, 0, .vertical);
    l.boxes[1] = ui.row(@src(), t, 1, .{ .expand = .horizontal, .pad = .{} });
    ui.spacer(@src(), t, 0, .horizontal);
    l.boxes[2] = ui.col(@src(), t, 2, panelStyle(t, min_w));
    l.n = 3;
    return l;
}
fn header(t: *const Tokens, title: []const u8, description: []const u8, closable: bool) bool {
    var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
    defer r.deinit();
    {
        var c = ui.col(@src(), t, 0, .{ .in_row = true });
        defer c.deinit();
        ui.text(@src(), t, 0, title, t.colors.popover_foreground, .heading, false);
        if (description.len > 0) ui.muted(@src(), t, 1, description, false);
    }
    ui.spacer(@src(), t, 1, .horizontal);
    return closable and ui.iconButton(@src(), t, 2, .x, "Close", t.colors.muted_foreground, true);
}

// ------------------------------------------------------------------ Dialog / Alert Dialog
/// Returns a layer to fill with the dialog body when open (null otherwise). `dt_us` drives the fade.
pub fn dialog(src: Src, t: *const Tokens, id: usize, s: *dialog_m.State, o: dialog_m.Options, title: []const u8, description: []const u8, dt_us: u64) ?Layer {
    s.advance(dt_us);
    if (!s.isOpen()) return null;
    const l = centered(src, t, id, @min(dialog_m.maxWidth(o.size), 560));
    if (header(t, title, description, o.show_close)) _ = s.close(.close_button);
    return l;
}
/// Right-aligned footer row for dialog actions.
pub fn footer(src: Src, t: *const Tokens, id: usize) ui.Box {
    const b = ui.row(src, t, id, .{ .expand = .horizontal, .margin = .{ .t = 12 } });
    ui.spacer(@src(), t, 0, .horizontal);
    return b;
}
/// Complete alert dialog requiring an explicit choice. Returns the model's result once decided.
pub fn alertDialog(src: Src, t: *const Tokens, id: usize, s: *alert_m.State, o: alert_m.Options, title: []const u8, description: []const u8) alert_m.Result {
    if (!s.m.isOpen()) return s.take();
    var l = centered(src, t, id, 420);
    defer l.end();
    _ = header(t, title, description, false);
    var f = footer(@src(), t, 1);
    defer f.deinit();
    if (actions.button(@src(), t, 1, o.cancel_label, .{ .variant = .outline }, true)) s.cancel();
    if (actions.button(@src(), t, 2, o.confirm_label, .{ .variant = if (o.destructive) .destructive else .default }, true)) s.confirm();
    return .pending;
}

// ------------------------------------------------------------------ Sheet / Drawer
pub fn sheet(src: Src, t: *const Tokens, id: usize, s: *sheet_m.State, o: sheet_m.Options, title: []const u8, description: []const u8, dt_us: u64) ?Layer {
    s.m.vis.advance(dt_us);
    if (!s.m.isOpen()) return null;
    var l = Layer{ .t = t };
    const vertical_edge = o.side == .top or o.side == .bottom;
    l.boxes[0] = if (vertical_edge) ui.col(src, t, id, .{ .expand = .both, .pad = .{} }) else ui.row(src, t, id, .{ .expand = .both, .pad = .{} });
    const first_is_panel = o.side == .left or o.side == .top;
    if (!first_is_panel) if (ui.button(@src(), t, 0, "", .{ .fill = t.colors.overlay, .text = t.colors.overlay, .radius = 0, .pad = .{}, .expand = .both })) {
        _ = s.close(.outside);
    };
    var ps = panelStyle(t, if (vertical_edge) 0 else o.size);
    ps.radius = 0;
    if (vertical_edge) {
        ps.expand = .horizontal;
        ps.min_h = o.size * 0.5;
    } else ps.expand = .vertical;
    l.boxes[1] = ui.col(@src(), t, 1, ps);
    l.n = 2;
    if (header(t, title, description, true)) _ = s.close(.close_button);
    return l;
}
/// Close a sheet layer; for left/top sheets the dismiss backdrop comes after the panel.
pub fn sheetEnd(l: *Layer, s: *sheet_m.State, o: sheet_m.Options) void {
    l.boxes[1].deinit();
    if (o.side == .left or o.side == .top) if (ui.button(@src(), l.t, 1, "", .{ .fill = l.t.colors.overlay, .text = l.t.colors.overlay, .radius = 0, .pad = .{}, .expand = .both })) {
        _ = s.close(.outside);
    };
    l.boxes[0].deinit();
    l.n = 0;
}
pub fn drawer(src: Src, t: *const Tokens, id: usize, s: *drawer_m.State, o: drawer_m.Options, title: []const u8, window_h: f32, dt_us: u64) ?Layer {
    s.m.vis.advance(dt_us);
    if (!s.m.isOpen()) return null;
    var l = Layer{ .t = t };
    l.boxes[0] = ui.col(src, t, id, .{ .expand = .both, .pad = .{} });
    if (ui.button(@src(), t, 0, "", .{ .fill = t.colors.overlay, .text = t.colors.overlay, .radius = 0, .pad = .{}, .expand = .both })) _ = s.m.requestClose(.outside);
    var ps = panelStyle(t, 0);
    ps.expand = .horizontal;
    ps.min_h = @max(80, s.height(o, window_h));
    l.boxes[1] = ui.col(@src(), t, 1, ps);
    l.n = 2;
    {
        var hr = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer hr.deinit();
        ui.spacer(@src(), t, 0, .horizontal);
        ui.rect(@src(), t, 1, .{ .fill = t.colors.muted_foreground, .radius = 3, .min_w = 48, .min_h = 5, .in_row = true });
        ui.spacer(@src(), t, 2, .horizontal);
    }
    ui.text(@src(), t, 1, title, t.colors.popover_foreground, .heading, false);
    {
        var sr = ui.row(@src(), t, 2, .{});
        defer sr.deinit();
        for (o.snaps, 0..) |snap, i| {
            var sb: [16]u8 = undefined;
            if (actions.button(@src(), t, i, ui.fmt(&sb, "{d:.0}%", .{snap * 100}), .{ .variant = if (s.snap == i) .secondary else .ghost, .size = .sm }, true)) s.snap = i;
        }
        if (actions.button(@src(), t, 99, "Close", .{ .variant = .outline, .size = .sm }, true)) _ = s.m.requestClose(.close_button);
    }
    return l;
}
pub fn drawerEnd(l: *Layer) void {
    l.boxes[1].deinit();
    l.boxes[0].deinit();
    l.n = 0;
}

// ------------------------------------------------------------------ Popover / Tooltip / Hover Card
/// Open popover: the trigger column and the attached panel. Fill the panel, then call `end()`.
pub const Popover = struct {
    outer: ui.Box,
    panel: ui.Box,
    pub fn end(p: *Popover) void {
        p.panel.deinit();
        p.outer.deinit();
    }
};
/// Trigger + attached panel (closes on trigger click; `close_on_outside` is honored by the caller's
/// own clicks through `State.dismiss`). Returns the open popover or null.
pub fn popover(src: Src, t: *const Tokens, id: usize, s: *popover_m.State, trigger_label: []const u8, min_w: f32) ?Popover {
    var c = ui.col(src, t, id, .{ .pad = .{} });
    if (actions.button(@src(), t, 0, trigger_label, .{ .variant = .outline }, false)) s.toggle();
    if (!s.isOpen()) {
        c.deinit();
        return null;
    }
    return .{ .outer = c, .panel = ui.col(@src(), t, 1, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.all(12), .min_w = min_w, .margin = .{ .t = 4 } }) };
}
/// Inline trigger with DVUI's native floating tooltip after the model's delay.
pub fn tooltip(src: Src, t: *const Tokens, id: usize, trigger_label: []const u8, tip: []const u8) bool {
    var b = ui.row(src, t, id, .{ .pad = .{} });
    const clicked = actions.button(@src(), t, 0, trigger_label, .{ .variant = .outline }, true);
    ui.tooltipFor(&b, id, "{s}", .{tip}, t.motion.tooltip_delay_ms);
    b.deinit();
    return clicked;
}
/// Rich preview shown beside its trigger while hovered (open/close intent delays from the model).
pub fn hoverCard(src: Src, t: *const Tokens, id: usize, s: *hover_m.State, trigger_label: []const u8, title: []const u8, body: []const u8, now_ms: u64) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    var trig = ui.row(@src(), t, 0, .{ .pad = ui.Pad.xy(2, 2), .in_row = true });
    ui.text(@src(), t, 0, trigger_label, t.colors.primary, .body, true);
    const hot = ui.hovered(&trig);
    trig.deinit();
    if (s.intent.update(hot, false, now_ms)) {
        var p = ui.col(@src(), t, 1, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.all(12), .min_w = 240, .margin = .{ .l = 8 } });
        defer p.deinit();
        ui.text(@src(), t, 0, title, t.colors.popover_foreground, .heading, false);
        ui.muted(@src(), t, 1, body, false);
    }
    if (s.intent.pending_since != null) ui.refresh();
}

// ------------------------------------------------------------------ Dropdown / Context menu
pub fn dropdownMenu(src: Src, t: *const Tokens, id: usize, s: *dropdown_m.State, trigger_label: []const u8, items: []const menu_m.Item, checked: []bool) ?menu_m.Event {
    var c = ui.col(src, t, id, .{ .pad = .{} });
    defer c.deinit();
    var lb: [64]u8 = undefined;
    if (actions.button(@src(), t, 0, ui.fmt(&lb, "{s}  v", .{trigger_label}), .{ .variant = .outline }, false)) s.toggle();
    if (!s.open) return null;
    const ev = nav.menuPanel(@src(), t, 1, items, checked, 220);
    if (ev) |e| if (e == .activated) s.toggle();
    return ev;
}
/// Context menu target area. DVUI right-click is not wired in Zevui yet, so the area opens on
/// primary click at its top-left; the menu model (`openAt`) is the same one a right-click would use.
pub fn contextMenu(src: Src, t: *const Tokens, id: usize, s: *context_m.State, area_label: []const u8, items: []const menu_m.Item, checked: []bool) ?menu_m.Event {
    var c = ui.col(src, t, id, .{ .pad = .{} });
    defer c.deinit();
    if (ui.button(@src(), t, 0, area_label, .{ .fill = null, .text = t.colors.muted_foreground, .border = t.colors.border, .radius = t.radius.md, .min_w = 260, .min_h = 60, .in_row = false })) {
        if (s.dd.open) s.dd.toggle() else s.openAt(.{ .x = 0, .y = 0 });
    }
    if (!s.dd.open) return null;
    const ev = nav.menuPanel(@src(), t, 1, items, checked, 220);
    if (ev) |e| if (e == .activated) s.dd.toggle();
    return ev;
}

// ------------------------------------------------------------------ Command
/// Command palette body (use inline, or inside `dialog`). Search updates the fuzzy model; grouped
/// results show shortcuts as Kbd. Returns the entry index chosen this frame.
pub fn command(src: Src, t: *const Tokens, id: usize, cmd: anytype, entries: []const command_m.Entry, edit: []u8, width: f32) ?u32 {
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .fill = t.colors.popover, .pad = ui.Pad.all(6), .min_w = width });
    defer c.deinit();
    if (ui.entry(@src(), t, 0, edit, .{ .placeholder = "Type a command or search...", .width = width - 30 })) {
        cmd.query.setText(ui.sliceZ(edit));
        cmd.update(entries);
    } else if (cmd.query.len == 0 and cmd.hit_len == 0) cmd.update(entries);
    var chosen: ?u32 = null;
    const hits = cmd.results();
    if (hits.len == 0) ui.muted(@src(), t, 1, "No results found.", false);
    for (hits, 0..) |h, i| {
        const e = entries[h.index];
        if (cmd.startsGroup(entries, i) and e.group.len > 0) ui.text(@src(), t, 1000 + i, e.group, t.colors.muted_foreground, .body, false);
        const hl = cmd.nav.highlight != null and cmd.nav.highlight.? == i;
        var r = ui.row(@src(), t, i, .{ .expand = .horizontal, .radius = t.radius.sm, .fill = if (hl) t.colors.accent else null, .pad = ui.Pad.xy(4, 0) });
        defer r.deinit();
        if (e.disabled) {
            ui.text(@src(), t, 0, e.label, ui.dim(t, t.colors.foreground, 0.45), .body, true);
        } else if (ui.ghost(@src(), t, 0, e.label, t.colors.popover_foreground, true)) {
            cmd.nav.highlight = i;
            chosen = cmd.accept();
        }
        ui.spacer(@src(), t, 1, .horizontal);
        if (e.shortcut.len > 0) actions.kbd(@src(), t, 2, e.shortcut, .windows);
    }
    return chosen;
}
pub const Rect = g.Rect;
pub const Color_ = Color;
