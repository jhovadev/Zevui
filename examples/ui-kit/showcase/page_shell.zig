//! Page 3 — App shell & overlays: Sidebar, Menubar, Breadcrumb, Tabs, Card, Accordion,
//! Collapsible, Separator, Resizable, Scroll Area, Dialog (composed), Command, Dropdown Menu,
//! Tooltip, Popover, Hover Card, Context Menu, Navigation Menu.
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;
const g = kit.geometry;
const style = kit.style;
const menu = kit.primitives.menu;

pub fn draw(x: *const Ctx) !void {
    const t = x.t;
    const m = t.metrics;
    const W: f32 = 1400;
    const H: f32 = 700;

    // Sidebar
    var sb = kit.navigation.sidebar.State.init();
    const so = kit.navigation.sidebar.Options{ .width = 220 };
    const sw = sb.width(so, W);
    try x.d.box(.{ .x = 0, .y = 0, .w = sw, .h = H }, style.surface(t, .sidebar), 0);
    try x.rect(.{ .x = 14, .y = 14, .w = 26, .h = 26 }, t.colors.primary, null, t.radius.md);
    try x.textC(.{ .x = 14, .y = 14, .w = 26, .h = 26 }, "Z", t.type.h4, t.colors.primary_foreground);
    try x.text(48, 26, "Zevui", t.type.h4, t.colors.foreground);
    try x.text(48, 40, "Native UI Kit", t.type.small, t.colors.muted_foreground);
    sb.toggleGroup(1);
    const groups = [_]struct { name: []const u8, items: []const []const u8 }{
        .{ .name = "Platform", .items = &.{ "Playground", "Components", "Registry", "Settings" } },
        .{ .name = "Projects (collapsed)", .items = &.{"CSV Explorer"} },
        .{ .name = "AI", .items = &.{ "Chat", "Agents", "Traces" } },
    };
    var y: f32 = 70;
    var idx: u32 = 0;
    sb.active = 1;
    for (groups, 0..) |grp, gi| {
        try x.text(14, y + 12, grp.name, t.type.small, t.colors.muted_foreground);
        try x.chevron(sw - 18, y + 8, if (sb.groupOpen(@intCast(gi))) .down else .right, t.colors.muted_foreground);
        y += 22;
        if (!sb.groupOpen(@intCast(gi))) continue;
        for (grp.items) |it| {
            const ir = g.Rect{ .x = 8, .y = y, .w = sw - 16, .h = m.menu_item_h + 2 };
            if (sb.active == idx) try x.rect(ir, t.colors.accent, null, t.radius.md);
            try x.rect(.{ .x = 16, .y = y + 8, .w = 12, .h = 12 }, .{ .r = 0, .g = 0, .b = 0, .a = 0 }, t.colors.muted_foreground, 3);
            try x.textL(.{ .x = 36, .y = y, .w = 160, .h = ir.h }, it, t.type.body, t.colors.foreground);
            y += ir.h + 2;
            idx += 1;
        }
        y += 8;
    }
    try x.d.push(.{ .circle = .{ .c = .{ .x = 30, .y = H - 30 }, .r = 14, .fill = kit.data_display.avatar.fallbackColor(t, "Jhoan Vergara") } });
    try x.textC(.{ .x = 16, .y = H - 44, .w = 28, .h = 28 }, "JV", t.type.small, kit.Color.hex(0xffffff));
    try x.text(52, H - 34, "Jhoan Vergara", t.type.small, t.colors.foreground);
    try x.text(52, H - 20, "Lima", t.type.small, t.colors.muted_foreground);

    // Menubar
    const mx0 = sw;
    try x.hline(mx0, W, 36);
    const menus = [_][]const u8{ "File", "Edit", "View", "Help" };
    var mb = kit.navigation.menubar.State{};
    mb.clickTrigger(1);
    var px = mx0 + 10;
    var edit_x: f32 = 0;
    for (menus, 0..) |mn, i| {
        const w = x.width(mn, t.type.body) + 20;
        const rr = g.Rect{ .x = px, .y = 6, .w = w, .h = 24 };
        if (mb.open == i) {
            try x.rect(rr, t.colors.accent, null, t.radius.sm);
            edit_x = px;
        }
        try x.textC(rr, mn, t.type.body, t.colors.foreground);
        px += w + 2;
    }
    // Breadcrumb (collapsed)
    var bc: [8]kit.navigation.breadcrumb.Shown = undefined;
    var seg: [8][]const u8 = undefined;
    const path = kit.navigation.breadcrumb.fromPath("C:\\Users\\dev\\zevui\\framework\\src\\ui\\components", &seg);
    const shown = kit.navigation.breadcrumb.collapse(path.len, 4, 1, &bc);
    px = mx0 + 20;
    for (shown, 0..) |s, i| {
        const txt = switch (s) {
            .crumb => |c| path[c],
            .ellipsis => "…",
        };
        const last = i + 1 == shown.len;
        try x.text(px, 62, txt, t.type.body, if (last) t.colors.foreground else t.colors.muted_foreground);
        px += x.width(txt, t.type.body) + 8;
        if (!last) {
            try x.chevron(px + 2, 58, .right, t.colors.muted_foreground);
            px += 14;
        }
    }
    // Tabs
    var tabs = kit.navigation.tabs.State{};
    tabs.key(.next, 4, &.{ false, false, true, false }, .automatic);
    const tl = [_][]const u8{ "Overview", "Analytics", "Reports", "Notifications" };
    const tr = g.Rect{ .x = mx0 + 20, .y = 76, .w = 430, .h = m.control_h + 6 };
    try x.rect(tr, t.colors.muted, null, t.radius.lg);
    px = tr.x + 3;
    for (tl, 0..) |l, i| {
        const w = (tr.w - 6) / 4;
        const rr = g.Rect{ .x = px, .y = tr.y + 3, .w = w, .h = tr.h - 6 };
        if (tabs.active == i) try x.d.box(rr, .{ .fill = t.colors.background, .text = t.colors.foreground, .border = t.colors.border }, t.radius.md);
        try x.textC(rr, l, t.type.body, if (i == 2) t.colors.muted_foreground.withAlpha(110) else if (tabs.active == i) t.colors.foreground else t.colors.muted_foreground);
        px += w;
    }
    // Cards row + accordion + resizable
    const cards = [_]struct { k: []const u8, v: []const u8, d: []const u8 }{ .{ .k = "Components", .v = "86", .d = "66 general + 20 AI" }, .{ .k = "Tests", .v = "100%", .d = "unit tests passing" }, .{ .k = "Allocs / frame", .v = "0", .d = "display list (bench)" } };
    for (cards, 0..) |c, i| {
        const cr = g.Rect{ .x = mx0 + 20 + @as(f32, @floatFromInt(i)) * 150, .y = 124, .w = 140, .h = 86 };
        const cl = kit.layout.card.layout(t, .{ .interactive = true, .selected = i == 0 }, .{});
        try x.d.box(cr, cl.paint, cl.radius);
        try x.text(cr.x + 12, cr.y + 22, c.k, t.type.small, t.colors.muted_foreground);
        try x.text(cr.x + 12, cr.y + 52, c.v, t.type.h2, t.colors.foreground);
        try x.text(cr.x + 12, cr.y + 72, c.d, t.type.small, t.colors.muted_foreground);
    }
    var acc = kit.layout.accordion.Accordion(3){};
    acc.toggle(1);
    acc.advance(1_000_000);
    const qs = [_][]const u8{ "Is it accessible?", "Is it native?", "Is it animated?" };
    y = 226;
    for (qs, 0..) |q, i| {
        try x.text(mx0 + 20, y + 18, q, t.type.body, t.colors.foreground);
        try x.chevron(mx0 + 440, y + 14, if (acc.isOpen(i)) .up else .down, t.colors.muted_foreground);
        y += 28;
        if (acc.isOpen(i)) {
            const h = 22 * acc.items[i].progress();
            try x.text(mx0 + 20, y + 12, "Yes. Zig + DVUI + SDL3; no browser runtime.", t.type.muted, t.colors.muted_foreground);
            y += h;
        }
        try x.hline(mx0 + 20, mx0 + 450, y + 4);
        y += 6;
    }
    // Resizable + scroll area + separator
    var rz = kit.layout.resizable.Group(2).init(.{ .{ .size = 50, .min = 20 }, .{ .size = 50, .min = 20 } });
    rz.keyStep(0, -15);
    const rr = g.Rect{ .x = mx0 + 20, .y = 344, .w = 430, .h = 120 };
    try x.rect(rr, .{ .r = 0, .g = 0, .b = 0, .a = 0 }, t.colors.border, t.radius.lg);
    const w0 = rr.w * rz.panels[0].size / 100;
    try x.textC(.{ .x = rr.x, .y = rr.y, .w = w0, .h = rr.h }, "Sidebar 35%", t.type.small, t.colors.muted_foreground);
    try x.d.push(.{ .line = .{ .a = .{ .x = rr.x + w0, .y = rr.y }, .b = .{ .x = rr.x + w0, .y = rr.bottom() }, .color = t.colors.border } });
    try x.rect(.{ .x = rr.x + w0 - 4, .y = rr.y + rr.h / 2 - 8, .w = 8, .h = 16 }, t.colors.border, null, 2);
    // scroll area inside right panel
    var sa = kit.layout.scroll_area.State{ .visibility = .always };
    sa.y.resize(600, rr.h - 16);
    sa.y.scrollTo(180);
    const inner = g.Rect{ .x = rr.x + w0 + 10, .y = rr.y + 8, .w = rr.w - w0 - 20, .h = rr.h - 16 };
    try x.d.push(.{ .clip_push = inner });
    const tags = [_][]const u8{ "v1.2.0-beta.48", "v1.2.0-beta.49", "v1.2.0-beta.50", "v1.2.0-beta.51", "v1.2.0-beta.52", "v1.2.0-beta.53", "v1.2.0-beta.54", "v1.2.0-beta.55", "v1.2.0-beta.56", "v1.2.0-beta.57" };
    for (tags, 0..) |tg, i| {
        const ty = inner.y + @as(f32, @floatFromInt(i)) * 30 - (sa.y.offset - 150);
        try x.text(inner.x, ty + 18, tg, t.type.body, t.colors.foreground);
        try x.hline(inner.x, inner.right() - 12, ty + 28);
    }
    try x.d.push(.clip_pop);
    const th = sa.y.thumb(inner.h, 20).?;
    try x.rect(.{ .x = inner.right() - 6, .y = inner.y + th.pos, .w = 5, .h = th.len }, t.colors.border.mix(t.colors.foreground, 0.2), null, 3);

    // Carousel + aspect ratio
    var car = kit.layout.carousel.State{};
    const co = kit.layout.carousel.Options{ .count = 5 };
    car.goTo(co, 2);
    const ar = kit.layout.aspect_ratio.fit(.{ .x = mx0 + 20, .y = 480, .w = 300, .h = 160 }, 16.0 / 9.0, .contain);
    try x.rect(ar, t.colors.chart[car.index], null, t.radius.lg);
    try x.textC(ar, "Slide 3 / 5 · 16:9", t.type.h4, kit.Color.hex(0xffffff));
    for (0..5) |i| try x.dot(ar.x + ar.w / 2 - 24 + @as(f32, @floatFromInt(i)) * 12, ar.bottom() + 12, 3, if (i == car.index) t.colors.foreground else t.colors.muted_foreground.withAlpha(120));

    // Dialog overlay (right half) — composed Dialog > Header > Field(Label+Input) > Footer(ButtonGroup)
    try x.rect(.{ .x = 700, .y = 40, .w = W - 700, .h = H - 40 }, t.colors.overlay, null, 0);
    var dlg = kit.overlays.dialog.State{};
    dlg.open();
    dlg.advance(1_000_000);
    const fr = kit.overlays.dialog.frame(t, .{ .x = 700, .y = 40, .w = W - 700, .h = 330 }, 250, .{ .size = .sm }, dlg);
    try x.d.box(fr.content, style.surface(t, .popover), t.radius.lg);
    try x.text(fr.content.x + 20, fr.content.y + 32, "Edit profile", t.type.h4, t.colors.foreground);
    try x.text(fr.content.x + 20, fr.content.y + 52, "Make changes to your profile here.", t.type.muted, t.colors.muted_foreground);
    try x.textC(.{ .x = fr.content.right() - 34, .y = fr.content.y + 12, .w = 20, .h = 20 }, "×", t.type.h4, t.colors.muted_foreground);
    const fields = [_][2][]const u8{ .{ "Name", "Jhoan Vergara" }, .{ "Username", "@jhovadev" } };
    for (fields, 0..) |f, i| {
        const fy = fr.content.y + 76 + @as(f32, @floatFromInt(i)) * 44;
        try x.d.label(fr.content.x + 100, fy + 20, f[0], t.type.small, t.colors.foreground, .end);
        try x.input(.{ .x = fr.content.x + 112, .y = fy + 4, .w = fr.content.w - 132, .h = m.control_h }, f[1], false, .{ .focused = i == 0 });
    }
    _ = try x.buttonAuto(fr.content.right() - 130, fr.content.bottom() - 48, "Save changes", .default, .{});
    _ = try x.buttonAuto(fr.content.right() - 210, fr.content.bottom() - 48, "Cancel", .outline, .{});

    // Command palette (real fuzzy ranking for "set")
    const entries = [_]kit.navigation.command.Entry{
        .{ .label = "Toggle Sidebar", .group = "View", .shortcut = "Ctrl+B" },
        .{ .label = "Open Settings", .group = "Preferences", .shortcut = "Ctrl+," },
        .{ .label = "settings.json", .group = "Files" },
        .{ .label = "Reset Layout", .group = "View" },
        .{ .label = "Theme: Graphite", .group = "Preferences", .keywords = "appearance dark" },
    };
    var cmd = kit.navigation.command.Command(8){};
    _ = cmd.query.insert("set");
    cmd.update(&entries);
    const cr = g.Rect{ .x = 724, .y = 390, .w = 330, .h = 280 };
    try x.d.box(cr, style.surface(t, .popover), t.radius.lg);
    try x.d.push(.{ .circle = .{ .c = .{ .x = cr.x + 18, .y = cr.y + 22 }, .r = 5, .stroke = t.colors.muted_foreground, .w = 1.4 } });
    try x.text(cr.x + 32, cr.y + 27, cmd.query.text(), t.type.body, t.colors.foreground);
    try x.hline(cr.x, cr.right(), cr.y + 44);
    y = cr.y + 50;
    for (cmd.results(), 0..) |h, i| {
        if (cmd.startsGroup(&entries, i)) {
            try x.text(cr.x + 12, y + 16, entries[h.index].group, t.type.small, t.colors.muted_foreground);
            y += 22;
        }
        const ir = g.Rect{ .x = cr.x + 6, .y = y, .w = cr.w - 12, .h = m.menu_item_h + 2 };
        if (cmd.nav.highlight == i) try x.rect(ir, t.colors.accent, null, t.radius.sm);
        try x.textL(.{ .x = ir.x + 8, .y = ir.y, .w = ir.w, .h = ir.h }, entries[h.index].label, t.type.body, t.colors.foreground);
        if (entries[h.index].shortcut.len > 0) try x.d.labelIn(.{ .x = ir.x, .y = ir.y, .w = ir.w - 8, .h = ir.h }, entries[h.index].shortcut, t.type.kbd, t.colors.muted_foreground, .end);
        y += ir.h;
    }

    // Dropdown menu from Edit (menubar) with checkbox/radio/submenu
    const items = [_]menu.Item{
        .{ .kind = .label, .label = "Edit" },
        .{ .label = "Undo", .shortcut = "Ctrl+Z" },
        .{ .label = "Redo", .shortcut = "Ctrl+Y", .disabled = true },
        .{ .kind = .separator },
        .{ .kind = .checkbox, .label = "Word wrap" },
        .{ .kind = .radio, .label = "Spaces", .group = 1 },
        .{ .kind = .radio, .label = "Tabs", .group = 1 },
        .{ .kind = .submenu, .label = "Find" },
        .{ .label = "Delete line", .destructive = true, .shortcut = "Ctrl+Shift+K" },
    };
    var checked = [_]bool{ false, false, false, false, true, true, false, false, false };
    var mm = menu.Menu{};
    _ = mm.key(.down, &items, &checked);
    _ = mm.key(.end, &items, &checked);
    _ = mm.key(.up, &items, &checked);
    const mr = g.Rect{ .x = edit_x, .y = 34, .w = 230, .h = 8 + 8 * (m.menu_item_h) + 9 };
    try x.d.box(mr, style.surface(t, .popover), t.radius.md);
    y = mr.y + 4;
    for (items, 0..) |it, i| {
        if (it.kind == .separator) {
            try x.hline(mr.x, mr.right(), y + 4);
            y += 9;
            continue;
        }
        const ir = g.Rect{ .x = mr.x + 4, .y = y, .w = mr.w - 8, .h = m.menu_item_h };
        if (mm.nav.highlight == i) try x.rect(ir, t.colors.accent, null, t.radius.sm);
        const fg = if (it.disabled) t.colors.muted_foreground.withAlpha(120) else if (it.destructive) t.colors.destructive else if (it.kind == .label) t.colors.muted_foreground else t.colors.foreground;
        try x.textL(.{ .x = ir.x + 24, .y = ir.y, .w = ir.w, .h = ir.h }, it.label, if (it.kind == .label) t.type.small else t.type.body, fg);
        if (it.kind == .checkbox and checked[i]) try x.check(ir.x + 10, ir.y + ir.h / 2, t.colors.foreground);
        if (it.kind == .radio and checked[i]) try x.dot(ir.x + 10, ir.y + ir.h / 2, 3, t.colors.foreground);
        if (it.kind == .submenu) try x.chevron(ir.right() - 10, ir.y + ir.h / 2, .right, t.colors.muted_foreground);
        if (it.shortcut.len > 0) try x.d.labelIn(.{ .x = ir.x, .y = ir.y, .w = ir.w - 6, .h = ir.h }, it.shortcut, t.type.kbd, t.colors.muted_foreground, .end);
        y += m.menu_item_h;
    }

    // Popover with arrow + tooltip + hover card (placement engine)
    const anchor = g.Rect{ .x = 1100, .y = 400, .w = 110, .h = m.control_h };
    try x.button(anchor, "Open popover", .outline, .{ .focused = true });
    const pl = kit.overlays.popover.layout(anchor, .{ .w = 240, .h = 110 }, .{ .w = W, .h = H }, .{});
    try x.d.box(pl.rect, style.surface(t, .popover), t.radius.md);
    const ap = [_]g.Point{ .{ .x = pl.arrow.x - 6, .y = pl.arrow.y + 1 }, .{ .x = pl.arrow.x, .y = pl.arrow.y - 6 }, .{ .x = pl.arrow.x + 6, .y = pl.arrow.y + 1 } };
    try x.d.push(.{ .polyline = .{ .pts = try x.d.dupePoints(&ap), .color = t.colors.border, .fill = t.colors.popover, .w = 1 } });
    try x.text(pl.rect.x + 14, pl.rect.y + 26, "Dimensions", t.type.h4, t.colors.foreground);
    try x.input(.{ .x = pl.rect.x + 14, .y = pl.rect.y + 40, .w = 212, .h = m.control_h }, "Width  100%", false, .{});
    try x.text(pl.rect.x + 14, pl.rect.y + 96, "Placement: flip + shift + arrow", t.type.small, t.colors.muted_foreground);
    const tip_anchor = g.Rect{ .x = 1250, .y = 400, .w = m.control_h, .h = m.control_h };
    try x.button(tip_anchor, "?", .outline, .{ .hovered = true });
    const tip = kit.overlays.tooltip.rect(tip_anchor, .{ .w = 104, .h = 26 }, .{ .w = W, .h = H }, .top);
    try x.rect(tip, t.colors.primary, null, t.radius.md);
    try x.textC(tip, "Add to library", t.type.small, t.colors.primary_foreground);
    // context menu flipped at window edge
    const cm = kit.overlays.context_menu.rect(.{ .x = 1390, .y = 690 }, .{ .w = 170, .h = 96 }, .{ .w = W, .h = H });
    try x.d.box(cm, style.surface(t, .popover), t.radius.md);
    for ([_][]const u8{ "Back", "Reload", "Inspect" }, 0..) |l, i| try x.textL(.{ .x = cm.x + 28, .y = cm.y + 6 + @as(f32, @floatFromInt(i)) * 28, .w = 120, .h = 28 }, l, t.type.body, t.colors.foreground);
    try x.text(cm.x - 220, cm.bottom() - 6, "Context menu flipped at the window edge →", t.type.small, t.colors.foreground);
}
