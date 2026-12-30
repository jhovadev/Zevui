//! Workbench pages rendered with the kit's DVUI adapters only (so they also run headless
//! against the DVUI contract shim). State lives in `workbench.zig`.
const std = @import("std");
const zevui = @import("zevui");
const kit = zevui.ui.kit;
const ad = zevui.ui.kit_dvui;
const ui = ad.ui;
const Tokens = kit.Tokens;
const wbm = @import("workbench.zig");
const Workbench = wbm.Workbench;

/// Header controls: Ctrl+K palette, theme, accent, density, reduced motion.
pub fn toolbar(w: *Workbench, t: *const Tokens) void {
    var r = ui.row(@src(), t, 70, .{ .pad = .{}, .in_row = true });
    defer r.deinit();
    var kb: [16]u8 = undefined;
    if (ad.actions.button(@src(), t, 0, "Command", .{ .variant = .outline, .size = .sm }, true)) w.openPalette();
    ad.actions.kbd(@src(), t, 1, Workbench.shortcutLabel(&kb), .windows);
    if (ui.iconButton(@src(), t, 2, if (w.appearance.theme.isLight()) .moon else .sun, "Toggle theme", t.colors.foreground, true)) w.runCommand(5);
    if (ui.iconButton(@src(), t, 3, .sparkles, "Next accent", t.colors.primary, true)) w.runCommand(8);
    if (ad.actions.button(@src(), t, 4, if (w.appearance.density == .compact) "Compact" else "Comfortable", .{ .variant = .ghost, .size = .sm }, true)) w.runCommand(6);
    if (ad.actions.button(@src(), t, 5, if (w.reduced_motion) "Motion: reduced" else "Motion: full", .{ .variant = .ghost, .size = .sm }, true)) w.reduced_motion = !w.reduced_motion;
}

/// Command palette overlay; returns true when it consumed the frame.
pub fn palette(w: *Workbench, t: *const Tokens) bool {
    if (!w.palette_open) return false;
    const s = kit.tokens.surfaces(t);
    var c = ui.col(@src(), t, 80, .{ .fill = s.bg_popover, .border = s.border_default, .radius = t.radius.lg, .pad = ui.Pad.all(10), .min_w = 420, .margin = .{ .b = 10 } });
    defer c.deinit();
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal, .pad = .{} });
        defer r.deinit();
        ui.icon(@src(), t, 0, .search, .sm, t.colors.muted_foreground, true);
        _ = ui.entry(@src(), t, 1, &w.palette_query, .{ .placeholder = "Type a command or page...", .width = 320, .in_row = true });
        if (ui.iconButton(@src(), t, 2, .x, "Close command palette", t.colors.muted_foreground, true)) w.closePalette();
    }
    ui.hline(@src(), t, 1, s.border_subtle);
    var hits: [wbm.commands.len]kit.primitives.fuzzy.Hit = undefined;
    const m = w.paletteMatches(&hits);
    if (m.len == 0) ui.muted(@src(), t, 2, "No matching commands.", false);
    for (m, 0..) |h, i| {
        const sel = i == @min(w.palette_sel, m.len -| 1);
        var r = ui.row(@src(), t, 10 + i, .{ .expand = .horizontal, .fill = if (sel) t.colors.accent else null, .radius = t.radius.sm, .pad = ui.Pad.xy(4, 0) });
        defer r.deinit();
        const cmd = wbm.commands[h.index];
        ui.icon(@src(), t, 0, switch (cmd.kind) {
            .page => .chevron_right,
            .theme => .sun,
            .density => .menu,
            .motion => .circle_dot,
            .accent => .sparkles,
        }, .sm, t.colors.muted_foreground, true);
        if (ui.ghost(@src(), t, 1, cmd.label, t.colors.foreground, true)) {
            w.runCommand(h.index);
            return true;
        }
    }
    return true;
}

/// Collapsible sidebar section with fuzzy page search.
pub fn sidebar(w: *Workbench, t: *const Tokens, active: bool) bool {
    var picked = false;
    var r = ui.row(@src(), t, 90, .{ .expand = .horizontal, .pad = .{} });
    defer r.deinit();
    if (ui.chevron(@src(), t, 0, !w.sidebar_collapsed, "Toggle workbench pages")) w.sidebar_collapsed = !w.sidebar_collapsed;
    if (ui.ghost(@src(), t, 1, "Workbench", if (active) t.colors.primary else t.colors.foreground, true)) picked = true;
    if (w.sidebar_collapsed) return picked;
    r.deinit();
    r = ui.row(@src(), t, 91, .{ .pad = .{} });
    var c = ui.col(@src(), t, 92, .{ .pad = ui.Pad.xy(14, 0) });
    defer c.deinit();
    _ = ui.entry(@src(), t, 0, &w.nav_query, .{ .placeholder = "Filter pages...", .width = 170 });
    var hits: [wbm.page_titles.len]kit.primitives.fuzzy.Hit = undefined;
    const m = kit.primitives.fuzzy.filter(ui.sliceZ(&w.nav_query), &wbm.page_titles, &hits);
    for (m) |h| {
        const p: wbm.Page = @fromBackingInt(@intCast(h.index));
        if (ui.ghost(@src(), t, 10 + h.index, wbm.page_titles[h.index], if (active and w.page == p) t.colors.primary else t.colors.muted_foreground, false)) {
            w.page = p;
            picked = true;
        }
    }
    return picked;
}

fn notice(t: *const Tokens, id: usize, title: []const u8, flag: []const u8) void {
    var al: kit.feedback.alert.State = .{};
    var b: [96]u8 = undefined;
    _ = ad.feedback.alert(@src(), t, id, &al, .{ .variant = .info }, title, ui.fmt(&b, "Rebuild with {s}=true to enable this page.", .{flag}));
}

pub fn iconsPage(w: *Workbench, t: *const Tokens) !void {
    {
        var card = ad.navigation.card(@src(), t, 0, "Icon sizes & tones", "Semantic IconId set: xs/sm/md/lg/xl, theme-inherited tones, decorative vs labelled", .{});
        defer card.deinit();
        var r = ui.row(@src(), t, 0, .{ .pad = .{} });
        defer r.deinit();
        inline for (comptime std.enums.values(kit.icon.Size), 0..) |sz, i| ui.icon(@src(), t, i, .settings, sz, t.colors.foreground, true);
        inline for (comptime std.enums.values(kit.icon.Tone), 0..) |tone, i| ui.icon(@src(), t, 10 + i, .circle_check, .md, tone.color(t), true);
        _ = ad.actions.button(@src(), t, 30, "Save", .{ .variant = .default }, true);
        _ = ui.iconButton(@src(), t, 31, .trash_2, "Delete", t.colors.@"error", true);
        _ = ui.iconButton(@src(), t, 32, .copy, "Copy", t.colors.muted_foreground, true);
        _ = ui.iconButton(@src(), t, 33, .external_link, "Open in new window", t.colors.muted_foreground, true);
    }
    var card = ad.navigation.card(@src(), t, 1, "ZLucide icon browser", "Virtualized, searchable grid; click an icon to copy its Zig identifier", .{});
    defer card.deinit();
    if (!wbm.has_zlucide) return notice(t, 0, "ZLucide disabled", "-Denable_zlucide");
    if (ui.entry(@src(), t, 0, &w.icon_query, .{ .placeholder = "Search 2,199 icons...", .width = 280 })) w.searchIcons();
    var nb: [96]u8 = undefined;
    ui.muted(@src(), t, 1, ui.fmt(&nb, "{d} matches  |  copied: {s}", .{ w.icon_hit_count, if (w.copied_len > 0) w.copiedText() else "-" }), false);
    const browser = zevui.adapters.zlucide_browser;
    var first_row: usize = 0;
    var last_row: usize = @min(browser.rowCount(w.icon_hit_count, Workbench.icon_cols), 6);
    if (wbm.has_zstack) if (w.z) |e| {
        e.icons.setViewport(240);
        e.icons.setScroll(w.icon_scroll);
        const vis = try e.icons.visible();
        if (vis.len > 0) {
            first_row = vis[0].index;
            last_row = vis[vis.len - 1].index + 1;
        } else last_row = 0;
    };
    var grid = ui.col(@src(), t, 2, .{ .min_h = 240, .pad = .{} });
    defer grid.deinit();
    for (first_row..last_row) |row| {
        var r = ui.row(@src(), t, 100 + row, .{ .pad = .{} });
        defer r.deinit();
        for (0..Workbench.icon_cols) |cix| {
            const k = row * Workbench.icon_cols + cix;
            if (k >= w.icon_hit_count) break;
            const idx = w.icon_hits[k];
            const e = browser.entry(idx);
            if (browser.bytes(idx)) |bytes| {
                if (ui.iconButtonBytes(@src(), t, cix, e.id, bytes, e.id, t.colors.foreground, .lg)) _ = w.copyIcon(idx);
            }
        }
    }
    var pr = ui.row(@src(), t, 3, .{ .pad = .{} });
    defer pr.deinit();
    if (ui.iconButton(@src(), t, 0, .arrow_up, "Scroll up", t.colors.muted_foreground, true)) w.icon_scroll = @max(0, w.icon_scroll - 200);
    if (ui.iconButton(@src(), t, 1, .arrow_down, "Scroll down", t.colors.muted_foreground, true)) w.icon_scroll += 200;
}

pub fn formPage(w: *Workbench, t: *const Tokens) !void {
    var card = ad.navigation.card(@src(), t, 0, "ZStack form playground", "Dirty/touched tracking, blur-gated errors, focus-first-invalid on submit", .{});
    defer card.deinit();
    if (!wbm.has_zstack) return notice(t, 0, "ZStack disabled", "-Denable_zstack");
    const e = w.z.?;
    const fa = &e.form;
    inline for (.{ .{ "name", &w.form_name, "Ada Lovelace" }, .{ "email", &w.form_email, "ada@example.com" } }, 0..) |f, i| {
        const v = fa.view(f[0]).?;
        var c = ui.col(@src(), t, 10 + i, .{ .margin = .{ .b = 6 }, .pad = .{} });
        defer c.deinit();
        ui.text(@src(), t, 0, v.label, if (w.form_focus != null and w.form_focus.? == i) t.colors.primary else t.colors.foreground, .body, false);
        if (ui.entry(@src(), t, 1, f[1], .{ .placeholder = f[2], .invalid = v.show_error, .width = 280 })) try fa.setText(f[0], ui.sliceZ(f[1]));
        var r = ui.row(@src(), t, 2, .{ .pad = .{} });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, "Done", t.colors.muted_foreground, true)) fa.blur(f[0]);
        if (v.show_error) {
            ui.icon(@src(), t, 1, .triangle_alert, .xs, t.colors.@"error", true);
            ui.text(@src(), t, 2, v.error_text.?, t.colors.@"error", .body, true);
        } else ui.muted(@src(), t, 3, if (v.dirty) "dirty" else "pristine", true);
    }
    var terms: kit.forms.checkbox.Value = if (w.form_terms) .checked else .unchecked;
    if (ad.inputs.checkbox(@src(), t, 20, &terms, "Accept the terms", "Required to submit", false)) {
        w.form_terms = terms == .checked;
        try fa.setBool("terms", w.form_terms);
    }
    if (fa.view("terms").?.show_error) ui.text(@src(), t, 21, fa.view("terms").?.error_text.?, t.colors.@"error", .body, false);
    var r = ui.row(@src(), t, 30, .{ .pad = .{} });
    defer r.deinit();
    if (ad.actions.button(@src(), t, 0, "Submit", .{ .variant = .default }, true)) try w.formSubmit();
    const d = fa.state();
    var b: [96]u8 = undefined;
    ui.muted(@src(), t, 1, ui.fmt(&b, "attempts {d} | valid {} | touched {}", .{ d.submission_attempts, d.is_valid, d.is_touched }), true);
    if (w.form_result) |ok| ad.data.badge(@src(), t, 2, if (ok) "Submitted" else "Fix errors", if (ok) .default else .destructive);
}

pub fn tablePage(w: *Workbench, t: *const Tokens) !void {
    var card = ad.navigation.card(@src(), t, 0, "Virtual DataTable - 10,000 rows", "zstack-table + zstack-table-virtual; filter debounced 150ms by zstack-pacer", .{});
    defer card.deinit();
    if (!wbm.has_zstack) return notice(t, 0, "ZStack disabled", "-Denable_zstack");
    const e = w.z.?;
    var tb = ui.row(@src(), t, 0, .{ .pad = .{}, .expand = .horizontal });
    {
        defer tb.deinit();
        ui.icon(@src(), t, 0, .list_filter, .sm, t.colors.muted_foreground, true);
        if (ui.entry(@src(), t, 1, &w.filter_edit, .{ .placeholder = "Filter 10k rows...", .width = 220, .in_row = true })) try w.filterInput();
        ui.spacer(@src(), t, 2, .horizontal);
        var b: [128]u8 = undefined;
        ui.muted(@src(), t, 3, ui.fmt(&b, "{d} rows | {d} rendered | {d} selected", .{ try e.table.rowCount(), e.table.last_visible, e.table.selectedCount() }), true);
    }
    const viewport: f32 = 10 * wbm.row_h;
    e.table.setViewport(viewport, w.table_scroll);
    var head = ui.row(@src(), t, 1, .{ .fill = t.colors.muted, .expand = .horizontal, .pad = ui.Pad.xy(8, 2) });
    for (wbm.column_titles, 0..) |title, ci| {
        var hc = ui.row(@src(), t, ci, .{ .min_w = 110, .pad = .{}, .in_row = true });
        defer hc.deinit();
        if (ui.ghost(@src(), t, 0, title, t.colors.foreground, true)) try e.table.toggleSort(wbm.columns[ci].id, false);
        switch (e.table.sortDir(wbm.columns[ci].id)) {
            .asc => ui.icon(@src(), t, 1, .arrow_up, .xs, t.colors.muted_foreground, true),
            .desc => ui.icon(@src(), t, 1, .arrow_down, .xs, t.colors.muted_foreground, true),
            .none => ui.gap(@src(), t, 1, 12, 12),
        }
    }
    head.deinit();
    var body = ui.col(@src(), t, 2, .{ .min_h = viewport, .expand = .horizontal, .pad = .{} });
    defer body.deinit();
    for (try e.table.visibleRows()) |vr| {
        const sel = e.table.isSelected(vr.row);
        var r = ui.row(@src(), t, 1000 + vr.item.index, .{ .expand = .horizontal, .fill = if (sel) t.colors.accent else null, .pad = ui.Pad.xy(8, 0) });
        defer r.deinit();
        var cb: kit.forms.checkbox.Value = if (sel) .checked else .unchecked;
        if (ad.inputs.checkbox(@src(), t, 0, &cb, "", "", false)) try e.table.toggleSelected(vr.row);
        const p = e.rows[vr.row.index];
        var b: [24]u8 = undefined;
        const cells = [_][]const u8{ ui.fmt(&b, "{d}", .{p.id}), p.name, p.team, p.status };
        for (cells, 0..) |cell, ci| {
            var cc = ui.row(@src(), t, 10 + ci, .{ .min_w = 110, .pad = .{}, .in_row = true });
            defer cc.deinit();
            ui.text(@src(), t, 0, cell, t.colors.foreground, .body, true);
        }
        var sb: [16]u8 = undefined;
        ui.muted(@src(), t, 20, ui.fmt(&sb, "{d}", .{p.score}), true);
    }
    var nav = ui.row(@src(), t, 3, .{ .pad = .{} });
    defer nav.deinit();
    const max_scroll = @max(0, e.table.totalHeight() - viewport);
    if (ui.iconButton(@src(), t, 0, .chevrons_left, "First rows", t.colors.muted_foreground, true)) w.table_scroll = 0;
    if (ui.iconButton(@src(), t, 1, .chevron_left, "Previous page", t.colors.muted_foreground, true)) w.table_scroll = @max(0, w.table_scroll - viewport);
    if (ui.iconButton(@src(), t, 2, .chevron_right, "Next page", t.colors.muted_foreground, true)) w.table_scroll = @min(max_scroll, w.table_scroll + viewport);
    if (ui.iconButton(@src(), t, 3, .chevrons_right, "Last rows", t.colors.muted_foreground, true)) w.table_scroll = max_scroll;
}

pub fn chartsPage(w: *Workbench, t: *const Tokens) void {
    var card = ad.navigation.card(@src(), t, 0, "Native charts", "zstack-charts scene + quadtree hover; painted with the kit's DVUI chart", .{});
    defer card.deinit();
    if (!wbm.has_zstack) return notice(t, 0, "ZStack disabled", "-Denable_zstack");
    const e = w.z.?;
    var area = ui.col(@src(), t, 1, .{ .min_w = wbm.chart_w, .min_h = wbm.chart_h, .pad = .{} });
    const series = [_]kit.data_display.chart.Series{.{ .name = "Revenue", .values = &wbm.revenue_f32 }};
    ad.data.chart(@src(), t, 0, &wbm.months, &series, .{ .kind = .bar, .width = wbm.chart_w, .height = wbm.chart_h - 40 });
    const local = ui.localMouse(&area);
    area.deinit();
    var b: [96]u8 = undefined;
    if (local) |m| if (e.chart.hover(m.x, m.y, 24)) |tip| {
        ui.text(@src(), t, 2, ui.fmt(&b, "{s}: {s} = {d}", .{ tip.series, wbm.months[tip.datum_index], wbm.revenue[tip.datum_index] }), t.colors.foreground, .body, false);
        return;
    };
    ui.muted(@src(), t, 3, ui.fmt(&b, "{d} hit-testable points. Hover a bar for its value.", .{e.chart.scene.points.len}), false);
}
