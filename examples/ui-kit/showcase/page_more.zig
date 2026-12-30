//! Page 5 — remaining surfaces: Alert Dialog, Sheet, Drawer, Dropdown Menu (submenu stack),
//! Hover Card, Navigation Menu, Collapsible, Separator, Message Scroller, Direction (RTL),
//! Suggestion.
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;
const g = kit.geometry;
const style = kit.style;
const menu = kit.primitives.menu;

pub fn draw(x: *const Ctx) !void {
    const t = x.t;
    const m = t.metrics;
    try x.text(24, 40, "Overlays, navigation & utilities", t.type.h2, t.colors.foreground);

    // Navigation menu with open panel
    var r = try x.section(.{ .x = 24, .y = 60, .w = 560, .h = 250 }, "Navigation Menu · hover intent + shared viewport");
    {
        const items = [_]kit.navigation.navigation_menu.Item{ .{ .label = "Getting started", .has_panel = true }, .{ .label = "Components", .has_panel = true }, .{ .label = "Docs" } };
        var nm = kit.navigation.navigation_menu.State{};
        nm.update(&items, 1, false, 0);
        nm.update(&items, 1, false, 250);
        nm.setPanelSize(400, 150, 1_000_000);
        var px = r.x;
        var anchor_x: f32 = r.x;
        for (items, 0..) |it, i| {
            const w = x.width(it.label, t.type.body) + 44;
            const rr = g.Rect{ .x = px, .y = r.y, .w = w, .h = m.control_h };
            if (nm.current == i) {
                try x.rect(rr, t.colors.accent, null, t.radius.md);
                anchor_x = px;
            }
            try x.textL(.{ .x = rr.x + 12, .y = rr.y, .w = w, .h = rr.h }, it.label, t.type.body, t.colors.foreground);
            if (it.has_panel) try x.chevron(rr.right() - 14, rr.y + rr.h / 2, if (nm.current == i) .up else .down, t.colors.muted_foreground);
            px += w + 4;
        }
        const vp = g.Rect{ .x = r.x, .y = r.y + m.control_h + 6, .w = nm.vp_w.value(), .h = nm.vp_h.value() };
        try x.d.box(vp, style.surface(t, .popover), t.radius.md);
        const links = [_][2][]const u8{ .{ "Alert Dialog", "Interrupting confirmation." }, .{ "Hover Card", "Preview behind a link." }, .{ "Progress", "Indicator of task completion." }, .{ "Scroll Area", "Native, styled scrolling." } };
        for (links, 0..) |l, i| {
            const cx = vp.x + 12 + @as(f32, @floatFromInt(i % 2)) * 194;
            const cy = vp.y + 12 + @as(f32, @floatFromInt(i / 2)) * 64;
            if (i == 0) try x.rect(.{ .x = cx - 6, .y = cy - 4, .w = 186, .h = 56 }, t.colors.accent, null, t.radius.md);
            try x.text(cx, cy + 14, l[0], t.type.small, t.colors.foreground);
            try x.text(cx, cy + 32, l[1], t.type.small, t.colors.muted_foreground);
        }
        try x.text(r.x, r.bottom() - 4, "Panel opened after 200 ms hover intent; switching triggers is instant.", t.type.small, t.colors.muted_foreground);
    }

    // Dropdown with submenu stack
    r = try x.section(.{ .x = 598, .y = 60, .w = 420, .h = 250 }, "Dropdown Menu · submenu stack + radio group");
    {
        const root = [_]menu.Item{ .{ .kind = .label, .label = "My account" }, .{ .label = "Profile", .shortcut = "Ctrl+P" }, .{ .kind = .checkbox, .label = "Show status bar" }, .{ .kind = .separator }, .{ .kind = .submenu, .label = "Theme", .child = 1 }, .{ .label = "Log out", .destructive = true } };
        const themes = [_]menu.Item{ .{ .kind = .radio, .label = "Graphite", .group = 1 }, .{ .kind = .radio, .label = "Light", .group = 1 }, .{ .kind = .radio, .label = "Contrast", .group = 1 } };
        var c0 = [_]bool{ false, false, true, false, false, false };
        var c1 = [_]bool{ true, false, false };
        const tables = [_][]const menu.Item{ &root, &themes };
        const checked = [_][]bool{ &c0, &c1 };
        var dd = kit.overlays.dropdown_menu.State{};
        _ = dd.key(.down, &tables, &checked);
        _ = dd.key(.down, &tables, &checked);
        _ = dd.key(.down, &tables, &checked);
        _ = dd.key(.right, &tables, &checked);
        _ = dd.key(.down, &tables, &checked);
        try x.button(.{ .x = r.x, .y = r.y, .w = 110, .h = m.control_h }, "Open menu", .outline, .{ .focused = true });
        const lv0 = g.Rect{ .x = r.x, .y = r.y + m.control_h + 4, .w = 200, .h = 6 * m.menu_item_h };
        try drawMenu(x, lv0, &root, &c0, dd.stack[0].nav.highlight);
        const sub_anchor = g.Rect{ .x = lv0.x, .y = lv0.y + 4 + 3 * m.menu_item_h + 9, .w = lv0.w, .h = m.menu_item_h };
        const lv1 = kit.overlays.dropdown_menu.submenuRect(sub_anchor, .{ .w = 160, .h = 3 * m.menu_item_h + 8 }, .{ .w = 1400, .h = 700 });
        try drawMenu(x, lv1, &themes, &c1, dd.stack[1].nav.highlight);
        var db: [32]u8 = undefined;
        try x.text(r.x + 216, r.y + 18, std.fmt.bufPrint(&db, "depth {d} · path {d}", .{ dd.depth, dd.path[1] }) catch "", t.type.small, t.colors.muted_foreground);
    }

    // Hover card + direction + suggestion + collapsible + separator
    r = try x.section(.{ .x = 1032, .y = 60, .w = 344, .h = 250 }, "Hover Card · Collapsible · Separator");
    {
        var hc = kit.overlays.hover_card.State{};
        const trig = g.Rect{ .x = r.x, .y = r.y, .w = 70, .h = 20 };
        _ = hc.update(.{ .x = r.x + 20, .y = r.y + 10 }, trig, null, false, 0);
        const open = hc.update(.{ .x = r.x + 20, .y = r.y + 10 }, trig, null, false, 700);
        try x.d.push(.{ .text = .{ .x = r.x, .y = r.y + 14, .s = "@zevui", .size = t.type.body.size, .color = t.colors.primary, .underline = true } });
        if (open) {
            const card = g.Rect{ .x = r.x, .y = r.y + 24, .w = 300, .h = 70 };
            try x.d.box(card, style.surface(t, .popover), t.radius.md);
            try x.d.push(.{ .circle = .{ .c = .{ .x = card.x + 28, .y = card.y + 30 }, .r = 16, .fill = t.colors.primary } });
            try x.textC(.{ .x = card.x + 12, .y = card.y + 14, .w = 32, .h = 32 }, "Z", t.type.body, t.colors.primary_foreground);
            try x.text(card.x + 54, card.y + 26, "@zevui", t.type.small, t.colors.foreground);
            try x.text(card.x + 54, card.y + 44, "Native Zig UI kit — DVUI + SDL3.", t.type.small, t.colors.muted_foreground);
            try x.text(card.x + 54, card.y + 60, "Opened after 700 ms hover", t.type.small, t.colors.muted_foreground);
        }
        var col = kit.layout.collapsible.State.init(false);
        _ = col.trigger();
        col.d.advance(90_000); // mid-animation frame
        const cy = r.y + 100;
        try x.text(r.x, cy + 14, "@jhovadev starred 2 repositories", t.type.small, t.colors.foreground);
        try x.chevron(r.right() - 10, cy + 10, .up, t.colors.muted_foreground);
        const full: f32 = 2 * 26;
        const hh = col.contentHeight(full);
        try x.d.push(.{ .clip_push = .{ .x = r.x, .y = cy + 24, .w = r.w, .h = hh } });
        for ([_][]const u8{ "david-vanderson/dvui", "jhovadev/Zevui" }, 0..) |rp, i| {
            const rr = g.Rect{ .x = r.x, .y = cy + 26 + @as(f32, @floatFromInt(i)) * 26, .w = r.w, .h = 22 };
            try x.d.box(rr, style.surface(t, .card), t.radius.md);
            try x.textL(.{ .x = rr.x + 10, .y = rr.y, .w = rr.w, .h = rr.h }, rp, t.type.code, t.colors.foreground);
        }
        try x.d.push(.clip_pop);
        var pb: [48]u8 = undefined;
        try x.d.label(r.right() - 22, cy + 14, std.fmt.bufPrint(&pb, "{d:.0}%", .{col.d.progress() * 100}) catch "", t.type.small, t.colors.muted_foreground, .end);
        const sr = kit.layout.separator.rect(.{ .x = r.x, .y = r.bottom() - 26, .w = r.w, .h = 10 }, t, .{});
        try x.rect(sr, kit.layout.separator.color(t), null, 0);
        var lx = r.x;
        for ([_][]const u8{ "Blog", "Docs", "Source" }, 0..) |s, i| {
            try x.text(lx, r.bottom() - 2, s, t.type.small, t.colors.foreground);
            lx += x.width(s, t.type.small) + 10;
            if (i < 2) {
                const vr = kit.layout.separator.rect(.{ .x = lx - 6, .y = r.bottom() - 13, .w = 2, .h = 14 }, t, .{ .orientation = .vertical });
                try x.rect(vr, kit.layout.separator.color(t), null, 0);
                lx += 4;
            }
        }
    }

    // Message scroller with jump-to-latest
    r = try x.section(.{ .x = 24, .y = 324, .w = 380, .h = 362 }, "Message Scroller · virtualized + jump to latest");
    {
        var ms = kit.data_display.message_scroller.State{};
        defer ms.deinit(x.d.gpa);
        var hs: [204]f32 = undefined;
        for (&hs, 0..) |*h, i| h.* = 30 + @as(f32, @floatFromInt((i * 37) % 3)) * 18;
        ms.setViewport(r.h - 10);
        try ms.setHeights(x.d.gpa, hs[0..200], 6);
        ms.scroll.scrollTo(ms.scroll.maxOffset() - 900);
        for (200..204) |k| try ms.setHeights(x.d.gpa, hs[0 .. k + 1], 6); // 4 arrivals while scrolled up
        const w = ms.window(0);
        try x.d.push(.{ .clip_push = .{ .x = r.x, .y = r.y, .w = r.w, .h = r.h - 10 } });
        for (w[0]..w[1]) |i| {
            const iy = r.y + ms.prefix.items[i] - ms.scroll.offset;
            const mine = i % 3 == 0;
            const bw: f32 = if (mine) 180 else 240;
            const br = g.Rect{ .x = if (mine) r.right() - bw else r.x, .y = iy, .w = bw, .h = hs[i] };
            try x.d.box(br, kit.data_display.bubble.paint(t, .default, if (mine) .end else .start), t.radius.lg);
            var lb: [24]u8 = undefined;
            try x.textL(.{ .x = br.x + 10, .y = br.y, .w = bw, .h = @min(br.h, 28) }, std.fmt.bufPrint(&lb, "message #{d}", .{i}) catch "", t.type.small, kit.data_display.bubble.paint(t, .default, if (mine) .end else .start).text);
        }
        try x.d.push(.clip_pop);
        if (ms.showJumpToLatest()) {
            var jb: [32]u8 = undefined;
            const s = std.fmt.bufPrint(&jb, "↓ Jump to latest ({d} new)", .{ms.scroll.unseen}) catch "";
            const pw = x.width(s, t.type.small) + 24;
            const pr = g.Rect{ .x = r.x + (r.w - pw) / 2, .y = r.bottom() - 46, .w = pw, .h = 26 };
            try x.d.box(pr, style.control(t, .default, .{}), 13);
            try x.textC(pr, s, t.type.small, t.colors.primary_foreground);
        }
        var wb: [48]u8 = undefined;
        try x.text(r.x, r.bottom() + 4, std.fmt.bufPrint(&wb, "drawing {d} of {d} messages", .{ w[1] - w[0], ms.prefix.items.len - 1 }) catch "", t.type.small, t.colors.muted_foreground);
    }

    // Alert dialog + sheet + drawer composed over a mock window
    const win = g.Rect{ .x = 418, .y = 324, .w = 600, .h = 362 };
    try x.d.box(win, style.surface(t, .card), t.radius.lg);
    try x.text(win.x + 12, win.y + 20, "Alert Dialog · Sheet · Drawer", t.type.small, t.colors.muted_foreground);
    {
        var dr = kit.overlays.drawer.State{};
        dr.open(0);
        dr.m.vis.advance(1_000_000);
        const scale = dr.backgroundScale();
        const inner = g.Rect{ .x = win.x + 12 + (1 - scale) * 150, .y = win.y + 30, .w = (win.w - 24) * scale, .h = win.h - 42 };
        try x.rect(inner, t.colors.background, t.colors.border, t.radius.md);
        try x.rect(inner, t.colors.overlay, null, t.radius.md);
        var sh = kit.overlays.sheet.State{};
        sh.open();
        sh.m.vis.advance(1_000_000);
        const shr = kit.overlays.sheet.rect(inner, .{ .side = .right, .size = 200 }, sh);
        try x.d.box(shr, style.surface(t, .popover), 0);
        try x.text(shr.x + 14, shr.y + 26, "Edit settings", t.type.h4, t.colors.foreground);
        try x.text(shr.x + 14, shr.y + 44, "Sheet · right · 200px", t.type.small, t.colors.muted_foreground);
        try x.input(.{ .x = shr.x + 14, .y = shr.y + 58, .w = shr.w - 28, .h = m.control_h }, "Graphite", false, .{});
        const dh = dr.height(.{ .snaps = &.{0.38} }, inner.h);
        const drr = g.Rect{ .x = inner.x, .y = inner.bottom() - dh, .w = inner.w - shr.w, .h = dh };
        try x.d.box(drr, style.surface(t, .popover), t.radius.xl);
        try x.rect(.{ .x = drr.x + drr.w / 2 - 24, .y = drr.y + 8, .w = 48, .h = 5 }, t.colors.muted, null, 3);
        try x.text(drr.x + 16, drr.y + 34, "Move goal", t.type.h4, t.colors.foreground);
        try x.text(drr.x + 16, drr.y + 52, "Drawer · snap 38% · drag to dismiss", t.type.small, t.colors.muted_foreground);
        try x.textC(.{ .x = drr.x, .y = drr.y + 62, .w = drr.w, .h = 50 }, "350 kcal/day", t.type.h2, t.colors.foreground);
        var ad = kit.overlays.alert_dialog.State{};
        ad.open();
        ad.outside(); // ignored: alert dialogs require a choice
        ad.m.vis.advance(1_000_000);
        const box = g.Rect{ .x = inner.x + 24, .y = inner.y + 24, .w = 330, .h = 120 };
        try x.d.box(box, style.surface(t, .popover), t.radius.lg);
        try x.text(box.x + 16, box.y + 28, "Delete 3 components?", t.type.h4, t.colors.foreground);
        try x.text(box.x + 16, box.y + 48, "Local edits in button.zig will be lost.", t.type.small, t.colors.muted_foreground);
        _ = try x.buttonAuto(box.right() - 90, box.bottom() - 44, "Delete", .destructive, .{});
        _ = try x.buttonAuto(box.right() - 166, box.bottom() - 44, "Cancel", .outline, .{ .focused = ad.m.focus_index == 0 });
    }

    // Direction + suggestion
    r = try x.section(.{ .x = 1032, .y = 324, .w = 344, .h = 362 }, "Direction (RTL) · Suggestion");
    {
        const dir = kit.utilities.direction.detect("مرحبا بالعالم");
        const row = g.Rect{ .x = r.x, .y = r.y, .w = r.w, .h = 36 };
        try x.rect(row, .{ .r = 0, .g = 0, .b = 0, .a = 0 }, t.colors.border, t.radius.md);
        const icon = kit.utilities.direction.mirrorX(dir, .{ .x = row.x + 8, .y = row.y + 8, .w = 20, .h = 20 }, row);
        try x.rect(icon, t.colors.primary, null, t.radius.sm);
        const txt_anchor = kit.utilities.direction.alignment(dir, .start);
        try x.d.labelIn(.{ .x = row.x + 36, .y = row.y, .w = row.w - 72, .h = row.h }, "مرحبا بالعالم", t.type.body, t.colors.foreground, if (txt_anchor == .end) .end else .start);
        try x.text(r.x, r.y + 56, if (dir == .rtl) "detect() → rtl · icon mirrored to the right" else "ltr", t.type.small, t.colors.muted_foreground);
        var sg = kit.ai.suggestion.State{};
        const chips = [_][]const u8{ "What is DVUI?", "Install button", "Show registry", "Run doctor", "Explain tokens" };
        var total: f32 = 0;
        var xs: [5]f32 = undefined;
        for (chips, 0..) |c, i| {
            xs[i] = total;
            total += x.width(c, t.type.small) + 30;
        }
        sg.scroll.resize(total, r.w);
        _ = sg.pick(3);
        sg.reveal(xs[3], x.width(chips[3], t.type.small) + 24);
        try x.d.push(.{ .clip_push = .{ .x = r.x, .y = r.y + 80, .w = r.w, .h = 40 } });
        for (chips, 0..) |c, i| {
            const w = x.width(c, t.type.small) + 24;
            const cr = g.Rect{ .x = r.x + xs[i] - sg.scroll.offset, .y = r.y + 86, .w = w, .h = 28 };
            try x.d.box(cr, style.control(t, .outline, .{ .focused = sg.nav.highlight == i }), 14);
            try x.textC(cr, c, t.type.small, t.colors.foreground);
        }
        try x.d.push(.clip_pop);
        try x.text(r.x, r.y + 140, "Focused chip revealed inside the horizontal scroller.", t.type.small, t.colors.muted_foreground);
    }
}

fn drawMenu(x: *const Ctx, r: g.Rect, items: []const menu.Item, checked: []const bool, hl: ?usize) !void {
    const t = x.t;
    const m = t.metrics;
    var h: f32 = 8;
    for (items) |it| h += if (it.kind == .separator) 9 else m.menu_item_h;
    const rr = g.Rect{ .x = r.x, .y = r.y, .w = r.w, .h = h };
    try x.d.box(rr, style.surface(t, .popover), t.radius.md);
    var y = rr.y + 4;
    for (items, 0..) |it, i| {
        if (it.kind == .separator) {
            try x.hline(rr.x, rr.right(), y + 4);
            y += 9;
            continue;
        }
        const ir = g.Rect{ .x = rr.x + 4, .y = y, .w = rr.w - 8, .h = m.menu_item_h };
        if (hl == i) try x.rect(ir, t.colors.accent, null, t.radius.sm);
        const fg = if (it.destructive) t.colors.destructive else if (it.kind == .label) t.colors.muted_foreground else t.colors.foreground;
        try x.textL(.{ .x = ir.x + 24, .y = ir.y, .w = ir.w, .h = ir.h }, it.label, if (it.kind == .label) t.type.small else t.type.body, fg);
        if (it.kind == .checkbox and checked[i]) try x.check(ir.x + 10, ir.y + ir.h / 2, t.colors.foreground);
        if (it.kind == .radio and checked[i]) try x.dot(ir.x + 10, ir.y + ir.h / 2, 3, t.colors.foreground);
        if (it.kind == .submenu) try x.chevron(ir.right() - 10, ir.y + ir.h / 2, .right, t.colors.muted_foreground);
        if (it.shortcut.len > 0) try x.d.labelIn(.{ .x = ir.x, .y = ir.y, .w = ir.w - 6, .h = ir.h }, it.shortcut, t.type.kbd, t.colors.muted_foreground, .end);
        y += m.menu_item_h;
    }
}
