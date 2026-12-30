//! DVUI data display: Table, Data Table, Calendar, Chart (bar/line/area/pie/sparkline), Badge, Avatar,
//! Code Block, File Tree, Item, Typography, Attachment, Bubble, Message, Message Scroller, Marker, Trace.
//! No per-frame heap use: labels are formatted into stack buffers, models own all dynamic memory.
const std = @import("std");
const dvui = @import("dvui");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const style = @import("../core/style.zig");
const table_m = @import("../components/data_display/table.zig");
const cal_m = @import("../components/data_display/calendar.zig");
const date_m = @import("../primitives/date.zig");
const chart_m = @import("../components/data_display/chart.zig");
const badge_m = @import("../components/data_display/badge.zig");
const avatar_m = @import("../components/data_display/avatar.zig");
const code_m = @import("../components/data_display/code_block.zig");
const tree_m = @import("../components/ai/file_tree.zig");
const item_m = @import("../components/layout/item.zig");
const typo_m = @import("../components/data_display/typography.zig");
const att_m = @import("../components/data_display/attachment.zig");
const bubble_m = @import("../components/data_display/bubble.zig");
const msg_m = @import("../components/data_display/message.zig");
const scroller_m = @import("../components/data_display/message_scroller.zig");
const marker_m = @import("../components/data_display/marker.zig");
const trace_m = @import("../components/data_display/trace.zig");
const pagination_m = @import("../components/navigation/pagination.zig");
const actions = @import("actions.zig");
const Src = ui.Src;

// ------------------------------------------------------------------ Badge
pub const BadgeVariant = badge_m.Variant;
pub fn badge(src: Src, t: *const Tokens, id: usize, label: []const u8, v: BadgeVariant) void {
    const p = ui.resolve(t, badge_m.paint(t, v));
    var b = ui.row(src, t, id, .{ .fill = if (v == .outline) null else p.fill, .border = if (v == .outline) t.colors.border else null, .radius = 999, .pad = ui.Pad.xy(8, 1) });
    defer b.deinit();
    ui.text(@src(), t, 0, label, p.text, .body, true);
}
pub fn badgeCount(src: Src, t: *const Tokens, id: usize, n: u32, max: u32) void {
    var buf: [16]u8 = undefined;
    badge(src, t, id, badge_m.countLabel(n, max, &buf), .destructive);
}

// ------------------------------------------------------------------ Typography
pub const TextVariant = typo_m.Variant;
pub fn typography(src: Src, t: *const Tokens, id: usize, v: TextVariant, s: []const u8) void {
    const r = typo_m.resolve(t, v);
    const font: ui.Font = switch (v) {
        .h1, .h2 => .title,
        .h3, .h4, .large => .heading,
        else => .body,
    };
    switch (v) {
        .blockquote => {
            var b = ui.row(src, t, id, .{ .border = t.colors.border, .bw = .{ .l = 2 }, .pad = .{ .l = 12, .t = 2, .b = 2 } });
            defer b.deinit();
            ui.text(@src(), t, 0, s, r.color, .body, true);
        },
        .code => {
            var b = ui.row(src, t, id, .{ .fill = t.colors.muted, .radius = 4, .pad = ui.Pad.xy(5, 1) });
            defer b.deinit();
            ui.text(@src(), t, 0, s, r.color, .body, true);
        },
        .list_item => {
            var b = ui.row(src, t, id, .{ .pad = .{ .l = r.indent } });
            defer b.deinit();
            ui.dot(@src(), t, 0, t.colors.muted_foreground, 4, true);
            ui.text(@src(), t, 1, s, r.color, .body, true);
        },
        else => ui.text(src, t, id, s, r.color, font, false),
    }
}

// ------------------------------------------------------------------ Avatar
pub fn avatar(src: Src, t: *const Tokens, id: usize, o: avatar_m.Options, in_row: bool) void {
    const d = avatar_m.diameter(o.size);
    var ib: [8]u8 = undefined;
    var r = ui.row(src, t, id, .{ .pad = .{}, .in_row = in_row });
    defer r.deinit();
    {
        // Images need a texture API that Zevui does not use yet: the model's fallback is always shown.
        var c = ui.row(@src(), t, 0, .{ .fill = avatar_m.fallbackColor(t, o.name), .radius = d / 2, .min_w = d, .min_h = d, .pad = ui.Pad.xy(d * 0.18, d * 0.12), .in_row = true });
        defer c.deinit();
        ui.text(@src(), t, 0, avatar_m.initials(o, &ib), Color.hex(0xffffff), .body, true);
    }
    if (avatar_m.presenceColor(t, o.presence)) |pc| ui.dot(@src(), t, 1, pc, 8, true);
}

// ------------------------------------------------------------------ Bubble / Message
pub fn bubbleBegin(src: Src, t: *const Tokens, id: usize, v: bubble_m.Variant, side: bubble_m.Side) ui.Box {
    const p = ui.resolve(t, bubble_m.paint(t, v, side));
    return ui.col(src, t, id, .{ .fill = if (v == .ghost) null else p.fill, .border = if (v == .outline) t.colors.border else null, .radius = t.radius.xl, .pad = ui.Pad.xy(12, 7), .text = p.text });
}
pub fn bubble(src: Src, t: *const Tokens, id: usize, s: []const u8, v: bubble_m.Variant, side: bubble_m.Side) void {
    const p = ui.resolve(t, bubble_m.paint(t, v, side));
    var b = bubbleBegin(src, t, id, v, side);
    defer b.deinit();
    ui.text(@src(), t, 0, s, p.text, .body, false);
}
pub const MessageOptions = struct { time: []const u8 = "", now_ms: u64 = 0, show_actions: bool = true };
/// Shared by the general catalog and AI Elements. Returns the action clicked, if any.
pub fn message(src: Src, t: *const Tokens, id: usize, m: msg_m.Message, o: MessageOptions) ?msg_m.Action {
    const user = m.isFromUser();
    const side: bubble_m.Side = if (user) .end else .start;
    var r = ui.row(src, t, id, .{ .expand = .horizontal, .margin = ui.Pad.xy(0, 3) });
    defer r.deinit();
    if (user) ui.spacer(@src(), t, 0, .horizontal);
    if (!user) avatar(@src(), t, 1, .{ .name = if (m.author.len > 0) m.author else "AI", .size = .sm }, false);
    var picked: ?msg_m.Action = null;
    {
        var c = ui.col(@src(), t, 2, .{ .pad = ui.Pad.xy(6, 0) });
        defer c.deinit();
        {
            var h = ui.row(@src(), t, 0, .{});
            defer h.deinit();
            ui.text(@src(), t, 0, if (m.author.len > 0) m.author else @tagName(m.role), t.colors.foreground, .body, true);
            if (o.time.len > 0) ui.muted(@src(), t, 1, o.time, true);
        }
        var b = bubbleBegin(@src(), t, 1, if (user) .default else .secondary, side);
        for (m.parts, 0..) |part, i| switch (part) {
            .text, .reasoning_summary => |s| ui.text(@src(), t, i, s, ui.resolve(t, bubble_m.paint(t, if (user) .default else .secondary, side)).text, .body, false),
            .code => |cd| codeBlock(@src(), t, i, cd.body, .{ .lang = .plain, .line_numbers = false }, null),
            else => {},
        };
        if (m.showCursor()) actions.spinnerDots(@src(), t, 99, t.colors.muted_foreground, 5, o.now_ms);
        b.deinit();
        if (o.show_actions and !user) {
            var acts: [7]msg_m.Action = undefined;
            var ar = ui.row(@src(), t, 2, .{});
            defer ar.deinit();
            for (msg_m.actionsFor(m, &acts), 0..) |a, i| {
                if (ui.ghost(@src(), t, i, @tagName(a), t.colors.muted_foreground, true)) picked = a;
            }
        }
    }
    if (user) avatar(@src(), t, 3, .{ .name = if (m.author.len > 0) m.author else "You", .size = .sm }, false);
    return picked;
}
/// Message Scroller: renders only the model's visible window and exposes "Jump to latest".
/// `drawRow(ctx, i)` draws message i; `ctx` is caller-owned (no allocation here).
pub fn messageScroller(src: Src, t: *const Tokens, id: usize, s: *scroller_m.State, count: usize, viewport_h: f32, ctx: anytype, comptime drawRow: fn (@TypeOf(ctx), usize) void) void {
    var c = ui.col(src, t, id, .{ .expand = .horizontal, .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(8), .min_h = viewport_h });
    defer c.deinit();
    s.setViewport(viewport_h);
    const measured = s.prefix.items.len == count + 1;
    const w = if (measured) s.window(1) else [2]usize{ 0, count };
    const from = @min(w[0], count);
    const to = @min(w[1], count);
    if (from > 0) {
        var b: [40]u8 = undefined;
        if (ui.ghost(@src(), t, 0, ui.fmt(&b, "Show {d} earlier", .{from}), t.colors.muted_foreground, false)) {
            s.scroll.scrollBy(-s.scroll.viewport);
            s.scroll.pinned = false;
        }
    }
    for (from..to) |i| drawRow(ctx, i);
    if (s.showJumpToLatest()) {
        if (ui.button(@src(), t, 1, "Jump to latest", .{ .fill = t.colors.secondary, .text = t.colors.foreground, .border = t.colors.border, .radius = 999, .in_row = false })) s.jumpToLatest();
    }
}

// ------------------------------------------------------------------ Code Block
pub fn codeBlock(src: Src, t: *const Tokens, id: usize, code: []const u8, o: code_m.Options, copy: ?*code_m.Copy) void {
    var c = ui.col(src, t, id, .{ .fill = t.colors.muted, .border = t.colors.border, .radius = t.radius.lg, .pad = .{}, .expand = .horizontal });
    defer c.deinit();
    if (o.title != null or copy != null) {
        var h = ui.row(@src(), t, 0, .{ .expand = .horizontal, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(10, 4) });
        defer h.deinit();
        ui.muted(@src(), t, 0, o.title orelse @tagName(o.lang), true);
        ui.spacer(@src(), t, 1, .horizontal);
        if (copy) |cp| if (ui.ghost(@src(), t, 2, if (cp.copied_at != null) "Copied" else "Copy", t.colors.muted_foreground, true)) {
            cp.copied_at = 1; // clipboard is a port; the app wires `Copy.copy` to its platform clipboard
        };
    }
    var body = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(10, 6) });
    defer body.deinit();
    var it = std.mem.splitScalar(u8, code, '\n');
    var ln: u32 = 1;
    while (it.next()) |line| : (ln += 1) {
        var r = ui.row(@src(), t, ln, .{ .fill = if (code_m.isHighlighted(o, ln)) t.colors.accent else null, .pad = .{} });
        defer r.deinit();
        if (o.line_numbers) {
            var nb: [12]u8 = undefined;
            ui.text(@src(), t, 0, ui.fmt(&nb, "{d: >3}  ", .{ln}), ui.dim(t, t.colors.muted_foreground, 0.7), .body, true);
        }
        var toks: [96]code_m.Token = undefined;
        for (code_m.tokenizeLine(o.lang, line, &toks), 0..) |tk, i| {
            const s = line[tk.start..][0..tk.len];
            const color = switch (tk.kind) {
                .keyword => t.colors.chart[3],
                .string => t.colors.success,
                .comment => t.colors.muted_foreground,
                .number => t.colors.warning,
                .builtin => t.colors.info,
                .type_name => t.colors.chart[0],
                else => t.colors.foreground,
            };
            ui.text(@src(), t, i + 1, s, color, .body, true);
        }
    }
}

// ------------------------------------------------------------------ Table / Data Table
pub const TableOptions = struct { striped: bool = true, compact: bool = false, footer: ?[]const []const u8 = null, width: f32 = 520 };
pub fn table(src: Src, t: *const Tokens, id: usize, cols: []const table_m.Column, rows: []const []const []const u8, o: TableOptions) void {
    var widths: [16]f32 = undefined;
    table_m.layoutColumns(cols, o.width, widths[0..cols.len]);
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = .{} });
    defer c.deinit();
    tableRow(@src(), t, 0, cols, widths[0..cols.len], null, t.colors.muted_foreground, null, true);
    for (rows, 0..) |r, i| tableRow(@src(), t, i + 1, cols, widths[0..cols.len], r, t.colors.foreground, if (o.striped and table_m.striped(i)) t.colors.muted else null, false);
    if (o.footer) |f| tableRow(@src(), t, rows.len + 1, cols, widths[0..cols.len], f, t.colors.foreground, t.colors.muted, true);
}
fn tableRow(src: Src, t: *const Tokens, id: usize, cols: []const table_m.Column, widths: []const f32, cells: ?[]const []const u8, fg: Color, bg: ?Color, header: bool) void {
    var r = ui.row(src, t, id, .{ .fill = bg, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = .{}, .expand = .horizontal });
    defer r.deinit();
    for (cols, 0..) |cdef, i| {
        var cell = ui.row(@src(), t, i, .{ .min_w = widths[i] - 16, .pad = ui.Pad.xy(8, if (header) 6 else 5) });
        defer cell.deinit();
        if (cdef.@"align" == .right) ui.spacer(@src(), t, 0, .horizontal);
        const s = if (cells) |cs| (if (i < cs.len) cs[i] else "") else cdef.header;
        ui.text(@src(), t, 1, s, fg, .body, true);
    }
}

/// Data Table over a `DataTable(Row)` model (sorting, global filter, selection, column visibility,
/// pagination). The row area uses DVUI's grid so only visible rows are laid out.
/// `filter_buf` is the caller-owned edit buffer for the search box; `gpa` is used only by the model's
/// `refresh` when sort/filter change (never on a plain redraw).
pub fn dataTable(src: Src, t: *const Tokens, id: usize, dt: anytype, gpa: std.mem.Allocator, filter_buf: []u8, height: f32) !void {
    var root = ui.col(src, t, id, .{ .expand = .horizontal });
    defer root.deinit();
    {
        var bar = ui.row(@src(), t, 0, .{ .expand = .horizontal, .margin = .{ .b = 6 } });
        defer bar.deinit();
        if (ui.entry(@src(), t, 0, filter_buf, .{ .placeholder = "Filter rows...", .width = 220, .in_row = true }))
            try dt.setGlobalFilter(gpa, ui.sliceZ(filter_buf));
        ui.spacer(@src(), t, 1, .horizontal);
        ui.muted(@src(), t, 2, "Columns:", true);
        for (dt.columns, 0..) |cdef, ci| if (cdef.hideable) {
            const vis = dt.isVisible(@intCast(ci));
            if (ui.button(@src(), t, ci + 10, cdef.header, .{ .fill = if (vis) t.colors.secondary else null, .text = if (vis) t.colors.foreground else t.colors.muted_foreground, .border = t.colors.border, .radius = t.radius.sm, .pad = ui.Pad.xy(6, 2) }))
                dt.toggleColumn(@intCast(ci));
        };
    }
    const rows = dt.pageRows();
    var g = dvui.grid(@src(), .{ .rows = rows.len, .scroll_opts = .{ .horizontal = .auto } }, ui.opts(t, 1, .{ .expand = .horizontal, .min_h = height, .border = t.colors.border, .radius = t.radius.lg, .fill = t.colors.background }));
    {
        defer g.deinit();
        {
            const h = g.colHeader(.{ .col = 0 }, ui.opts(t, 0, .{ .fill = t.colors.muted, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(8, 5) }));
            defer h.deinit();
            const all = dt.selection.count() > 0 and dt.selection.count() >= dt.view.items.len;
            var sel_all = all;
            if (dvui.checkbox(@src(), &sel_all, "", .{})) dt.toggleAllFiltered();
        }
        var vc: usize = 1;
        for (dt.columns, 0..) |cdef, ci| {
            if (!dt.isVisible(@intCast(ci))) continue;
            const h = g.colHeader(.{ .col = vc }, ui.opts(t, 0, .{ .fill = t.colors.muted, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(8, 5) }));
            defer h.deinit();
            var lb: [64]u8 = undefined;
            const sort_icon: ?ui.IconId = if (dt.sortDir(@intCast(ci))) |d| (if (d == .asc) .arrow_up else .arrow_down) else null;
            if (cdef.sortable) {
                var hr = ui.row(@src(), t, ci, .{ .pad = .{} });
                defer hr.deinit();
                if (ui.ghost(@src(), t, 0, ui.fmt(&lb, "{s}", .{cdef.header}), t.colors.foreground, true)) try dt.toggleSort(gpa, @intCast(ci), false);
                if (sort_icon) |si| ui.icon(@src(), t, 1, si, .xs, t.colors.muted_foreground, true) else ui.gap(@src(), t, 1, 12, 12);
            } else ui.text(@src(), t, ci, cdef.header, t.colors.muted_foreground, .body, false);
            vc += 1;
        }
        const first, const last = g.rowsVisible();
        for (first..@min(last, rows.len)) |ri| {
            const ix = rows[ri];
            const selected = dt.selection.isSelected(ix);
            const bg: ?Color = if (selected) t.colors.accent else if (table_m.striped(ri)) t.colors.card else null;
            {
                var cell = g.cell(.{ .col = 0, .row = ri }, ui.opts(t, 0, .{ .fill = bg, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(8, 4) }));
                defer cell.deinit();
                var on = selected;
                if (dvui.checkbox(@src(), &on, "", .{ .id_extra = ri })) dt.selection.toggle(ix);
            }
            var col_i: usize = 1;
            for (dt.columns, 0..) |cdef, ci| {
                if (!dt.isVisible(@intCast(ci))) continue;
                var cell = g.cell(.{ .col = col_i, .row = ri }, ui.opts(t, 0, .{ .fill = bg, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(8, 4), .min_w = cdef.layout.min }));
                defer cell.deinit();
                var scratch: [128]u8 = undefined;
                ui.text(@src(), t, ri * 64 + col_i, cdef.text(&dt.rows[ix], &scratch), t.colors.foreground, .body, false);
                col_i += 1;
            }
        }
    }
    {
        var f = ui.row(@src(), t, 2, .{ .expand = .horizontal, .margin = .{ .t = 6 } });
        defer f.deinit();
        var sb: [64]u8 = undefined;
        ui.muted(@src(), t, 0, ui.fmt(&sb, "{d} of {d} row(s) selected", .{ dt.selection.count(), dt.view.items.len }), true);
        ui.spacer(@src(), t, 1, .horizontal);
        var pb: [32]u8 = undefined;
        ui.muted(@src(), t, 2, ui.fmt(&pb, "Page {d} of {d}", .{ dt.page.page + 1, @max(dt.page.pages(), 1) }), true);
        if (actions.button(@src(), t, 3, "Previous", .{ .variant = .outline, .size = .sm, .disabled = !dt.page.hasPrev() }, true)) dt.page.prev();
        if (actions.button(@src(), t, 4, "Next", .{ .variant = .outline, .size = .sm, .disabled = !dt.page.hasNext() }, true)) dt.page.next();
    }
}

// ------------------------------------------------------------------ Calendar
const month_names = [_][]const u8{ "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" };
const day_names = [_][]const u8{ "Su", "Mo", "Tu", "We", "Th", "Fr", "Sa" };
/// Full Gregorian month grid (single/range/multiple) with month/year navigation. Returns true when
/// the selection changed this frame.
pub fn calendar(src: Src, t: *const Tokens, id: usize, s: *cal_m.State, o: cal_m.Options) bool {
    var changed = false;
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(10), .fill = t.colors.popover });
    defer c.deinit();
    {
        var h = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer h.deinit();
        if (ui.iconButton(@src(), t, 0, .chevrons_left, "Previous year", t.colors.muted_foreground, true)) s.month = s.month.addMonths(-12);
        if (ui.iconButton(@src(), t, 1, .chevron_left, "Previous month", t.colors.foreground, true)) s.prevMonth();
        ui.spacer(@src(), t, 2, .horizontal);
        var mb: [32]u8 = undefined;
        ui.text(@src(), t, 3, ui.fmt(&mb, "{s} {d}", .{ month_names[s.month.month - 1], s.month.year }), t.colors.foreground, .heading, true);
        ui.spacer(@src(), t, 4, .horizontal);
        if (ui.iconButton(@src(), t, 5, .chevron_right, "Next month", t.colors.foreground, true)) s.nextMonth();
        if (ui.iconButton(@src(), t, 6, .chevrons_right, "Next year", t.colors.muted_foreground, true)) s.month = s.month.addMonths(12);
    }
    const cell_w: f32 = if (t.appearance.density == .compact) 24 else 30;
    {
        var w = ui.row(@src(), t, 1, .{});
        defer w.deinit();
        for (0..7) |i| {
            const wd = (@as(usize, @backingInt(o.week_start)) + i) % 7;
            var b = ui.row(@src(), t, i, .{ .min_w = cell_w, .pad = ui.Pad.xy(4, 2) });
            defer b.deinit();
            ui.muted(@src(), t, 0, day_names[wd], true);
        }
    }
    const grid = s.grid(o, 0);
    for (0..6) |r| {
        var w = ui.row(@src(), t, 10 + r, .{});
        defer w.deinit();
        for (0..7) |cix| {
            const i = r * 7 + cix;
            const d = grid.cells[i];
            const ds = s.dayState(o, d, s.month);
            var nb: [4]u8 = undefined;
            const label = ui.fmt(&nb, "{d}", .{d.day});
            const fill: ?Color = if (ds.selected) t.colors.primary else if (ds.in_range) t.colors.accent else if (ds.today) t.colors.secondary else null;
            const fg = if (ds.selected) t.colors.primary_foreground else if (ds.outside or ds.disabled) ui.dim(t, t.colors.muted_foreground, 0.6) else t.colors.foreground;
            if (ds.disabled) {
                var b = ui.row(@src(), t, i, .{ .min_w = cell_w - 8, .pad = ui.Pad.xy(4, 3) });
                defer b.deinit();
                ui.text(@src(), t, 0, label, fg, .body, true);
            } else if (ui.button(@src(), t, i, label, .{ .fill = fill, .text = fg, .radius = t.radius.md, .pad = ui.Pad.xy(4, 3), .min_w = cell_w - 8, .border = if (ds.today and !ds.selected) t.colors.border else null })) {
                changed = s.select(o, d) or changed;
                if (ds.outside) s.month = d.startOfMonth();
            }
        }
    }
    return changed;
}

// ------------------------------------------------------------------ Chart
pub const ChartKind = enum { bar, line, area, pie, sparkline };
pub const ChartOptions = struct { kind: ChartKind = .bar, width: f32 = 420, height: f32 = 160, legend: bool = true };
/// Native chart from DVUI rectangles (no allocation per frame). Bars/points get native tooltips with
/// the exact value; pie renders as a proportional ring bar (DVUI arcs are not used by Zevui yet).
pub fn chart(src: Src, t: *const Tokens, id: usize, labels: []const []const u8, series: []const chart_m.Series, o: ChartOptions) void {
    var root = ui.col(src, t, id, .{});
    defer root.deinit();
    if (series.len == 0 or labels.len == 0) {
        ui.muted(@src(), t, 0, "No data", false);
        return;
    }
    switch (o.kind) {
        .pie => pie(t, labels, series[0], o),
        .sparkline => spark(t, series[0], o),
        else => cartesian(t, labels, series, o),
    }
    if (o.legend) {
        var l = ui.row(@src(), t, 9, .{ .margin = .{ .t = 6 } });
        defer l.deinit();
        if (o.kind == .pie) {
            for (labels, 0..) |lab, i| legendChip(t, i, lab, t.colors.chart[i % 5]);
        } else for (series, 0..) |s, i| legendChip(t, i, s.name, t.colors.chart[s.color_index % 5]);
    }
}
fn legendChip(t: *const Tokens, i: usize, s: []const u8, c: Color) void {
    var r = ui.row(@src(), t, i, .{ .pad = ui.Pad.xy(4, 0), .in_row = true });
    defer r.deinit();
    ui.rect(@src(), t, 0, .{ .fill = c, .radius = 2, .min_w = 10, .min_h = 10, .in_row = true });
    ui.muted(@src(), t, 1, s, true);
}
fn cartesian(t: *const Tokens, labels: []const []const u8, series: []const chart_m.Series, o: ChartOptions) void {
    const ext = chart_m.extent(series, false);
    const scale = chart_m.niceScale(ext[0], ext[1], 5, true);
    var body = ui.row(@src(), t, 1, .{});
    defer body.deinit();
    {
        // Y axis: ticks spread over the plot height (top = max).
        var ax = ui.col(@src(), t, 0, .{ .min_h = o.height, .pad = ui.Pad.xy(4, 0) });
        defer ax.deinit();
        var tb: [8]f32 = undefined;
        const ticks = scale.ticks(&tb);
        var k = ticks.len;
        while (k > 0) {
            k -= 1;
            var nb: [16]u8 = undefined;
            ui.muted(@src(), t, k, ui.fmt(&nb, "{d}", .{ticks[k]}), false);
            if (k > 0) ui.spacer(@src(), t, 100 + k, .vertical);
        }
    }
    var plot = ui.row(@src(), t, 1, .{ .border = t.colors.border, .bw = .{ .l = 1, .b = 1 }, .pad = ui.Pad.xy(4, 0) });
    defer plot.deinit();
    const n = labels.len;
    const slot = o.width / @as(f32, @floatFromInt(n));
    for (0..n) |i| {
        var colm = ui.col(@src(), t, i, .{ .min_w = slot - 2, .pad = .{} });
        defer colm.deinit();
        var area = ui.row(@src(), t, 0, .{ .min_h = o.height, .pad = .{} });
        switch (o.kind) {
            .bar => {
                const bw = @max(4, (slot * 0.7) / @as(f32, @floatFromInt(series.len)));
                for (series, 0..) |s, si| {
                    const v = if (i < s.values.len) s.values[i] else 0;
                    const h = o.height - scale.map(v, 0, o.height);
                    var b = ui.col(@src(), t, si, .{ .min_w = bw, .min_h = o.height, .pad = .{}, .margin = .{ .r = 2 } });
                    ui.rect(@src(), t, 0, .{ .min_w = bw, .min_h = @max(0, o.height - h) });
                    var bar = ui.row(@src(), t, 1, .{ .fill = t.colors.chart[s.color_index % 5], .radius = 3, .min_w = bw, .min_h = @max(1, h), .pad = .{} });
                    ui.tooltipFor(&bar, si, "{s} / {s}: {d}", .{ labels[i], s.name, v }, t.motion.tooltip_delay_ms / 4);
                    bar.deinit();
                    b.deinit();
                }
            },
            .line, .area => {
                // Points stacked top-to-bottom in one column: sort series by pixel height.
                var order: [8]usize = undefined;
                const m = @min(series.len, order.len);
                for (0..m) |k| order[k] = k;
                std.mem.sort(usize, order[0..m], .{ series, i }, struct {
                    fn lt(ctx: struct { []const chart_m.Series, usize }, a: usize, b: usize) bool {
                        return val(ctx[0][a], ctx[1]) > val(ctx[0][b], ctx[1]);
                    }
                }.lt);
                var stack = ui.col(@src(), t, 0, .{ .min_w = slot * 0.5, .min_h = o.height, .pad = .{} });
                var y: f32 = 0;
                const d: f32 = 8;
                for (order[0..m], 0..) |si, k| {
                    const v = val(series[si], i);
                    const top = @max(y, o.height - scale.map(v, 0, o.height) - d / 2);
                    ui.rect(@src(), t, k * 2, .{ .min_h = @max(0, top - y), .min_w = 1 });
                    var p = ui.row(@src(), t, k * 2 + 1, .{ .fill = t.colors.chart[series[si].color_index % 5], .radius = d / 2, .min_w = d, .min_h = d, .pad = .{} });
                    ui.tooltipFor(&p, k, "{s} / {s}: {d}", .{ labels[i], series[si].name, v }, 0);
                    p.deinit();
                    y = top + d;
                    if (o.kind == .area and k + 1 == m) ui.rect(@src(), t, 50, .{ .fill = ui.dim(t, t.colors.chart[series[si].color_index % 5], 0.3), .min_w = d, .expand = .vertical });
                }
                stack.deinit();
            },
            else => {},
        }
        area.deinit();
        ui.muted(@src(), t, 1, labels[i], false);
    }
}
fn val(s: chart_m.Series, i: usize) f32 {
    return if (i < s.values.len) s.values[i] else 0;
}
fn pie(t: *const Tokens, labels: []const []const u8, s: chart_m.Series, o: ChartOptions) void {
    var sl: [16]chart_m.Slice = undefined;
    const parts = chart_m.slices(s.values, &sl);
    var r = ui.row(@src(), t, 1, .{ .radius = 6, .pad = .{}, .border = t.colors.border });
    defer r.deinit();
    for (parts, 0..) |p, i| {
        var seg = ui.row(@src(), t, i, .{ .fill = t.colors.chart[i % 5], .min_w = @max(2, o.width * p.fraction), .min_h = 22, .pad = .{} });
        ui.tooltipFor(&seg, i, "{s}: {d:.1}%", .{ if (i < labels.len) labels[i] else "", p.fraction * 100 }, 0);
        seg.deinit();
    }
}
fn spark(t: *const Tokens, s: chart_m.Series, o: ChartOptions) void {
    const ext = chart_m.extent(&.{s}, false);
    const scale = chart_m.niceScale(ext[0], ext[1], 3, true);
    var r = ui.row(@src(), t, 1, .{ .pad = .{} });
    defer r.deinit();
    const w = @max(2, o.width / @as(f32, @floatFromInt(@max(s.values.len, 1))) - 1);
    for (s.values, 0..) |v, i| {
        const h = o.height - scale.map(v, 0, o.height);
        var c = ui.col(@src(), t, i, .{ .min_h = o.height, .pad = .{}, .margin = .{ .r = 1 } });
        defer c.deinit();
        ui.rect(@src(), t, 0, .{ .min_w = w, .min_h = @max(0, o.height - h) });
        ui.rect(@src(), t, 1, .{ .fill = t.colors.chart[s.color_index % 5], .min_w = w, .min_h = @max(1, h), .radius = 1 });
    }
}

// ------------------------------------------------------------------ File Tree
fn fileIconColor(t: *const Tokens, name: []const u8) Color {
    return if (std.mem.startsWith(u8, name, "folder")) t.colors.warning else if (std.mem.eql(u8, name, "file-code")) t.colors.info else t.colors.muted_foreground;
}
/// Hierarchical tree with indentation guides, folder/file swatches, change tint and selection.
/// Returns the index of a file activated this frame.
pub fn fileTree(src: Src, t: *const Tokens, id: usize, f: *tree_m.FileTree) ?usize {
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(6) });
    defer c.deinit();
    var opened: ?usize = null;
    var it = f.t.visible();
    while (it.next()) |i| {
        const n = f.t.nodes[i];
        const sel = f.selected != null and f.selected.? == i;
        var r = ui.row(@src(), t, i, .{ .fill = if (sel) t.colors.accent else null, .radius = 4, .pad = ui.Pad.xy(2, 0), .expand = .horizontal });
        defer r.deinit();
        for (0..n.depth) |d| {
            ui.gap(@src(), t, d * 2, 7, 1);
            ui.vline(@src(), t, d * 2 + 1, t.colors.border, 18);
        }
        ui.gap(@src(), t, 90, 4, 1);
        const icon = f.icon(i);
        const branch = n.branch;
        if (branch) ui.icon(@src(), t, 91, if (f.t.isExpanded(i)) .chevron_down else .chevron_right, .xs, t.colors.muted_foreground, true) else ui.gap(@src(), t, 91, 12, 12);
        ui.rect(@src(), t, 92, .{ .fill = fileIconColor(t, icon), .radius = if (branch) 2 else 1, .min_w = if (branch) 12 else 9, .min_h = if (branch) 9 else 11, .in_row = true, .margin = ui.Pad.xy(4, 0) });
        const change: tree_m.Change = if (i < f.changes.len) f.changes[i] else .none;
        const fg = switch (change) {
            .added => t.colors.success,
            .modified => t.colors.warning,
            .deleted => t.colors.@"error",
            .none => t.colors.foreground,
        };
        if (ui.ghost(@src(), t, 93, n.label, if (n.disabled) t.colors.muted_foreground else fg, true) and !n.disabled) {
            if (f.activate(i)) |file| opened = file;
        }
    }
    return opened;
}

// ------------------------------------------------------------------ Item / Attachment / Marker / Trace
pub const ItemOptions = struct { title: []const u8, subtitle: []const u8 = "", badge: ?[]const u8 = null, action: ?[]const u8 = null, avatar: ?[]const u8 = null, variant: item_m.Variant = .default };
/// Reusable list row; returns true when the trailing action is clicked.
pub fn item(src: Src, t: *const Tokens, id: usize, o: ItemOptions) bool {
    const s = item_m.layout(t, .{ .w = 400, .h = 48 }, .{ .variant = o.variant }, .{});
    const p = ui.resolve(t, s.paint);
    var r = ui.row(src, t, id, .{ .fill = if (o.variant == .default) null else p.fill, .border = if (o.variant == .outline) t.colors.border else null, .radius = s.radius, .pad = ui.Pad.xy(10, 6), .expand = .horizontal });
    defer r.deinit();
    if (o.avatar) |a| avatar(@src(), t, 0, .{ .name = a, .size = .sm }, true);
    {
        var c = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(8, 0), .in_row = true });
        defer c.deinit();
        ui.text(@src(), t, 0, o.title, t.colors.foreground, .body, false);
        if (o.subtitle.len > 0) ui.muted(@src(), t, 1, o.subtitle, false);
    }
    ui.spacer(@src(), t, 2, .horizontal);
    if (o.badge) |b| badge(@src(), t, 3, b, .secondary);
    if (o.action) |a| return actions.button(@src(), t, 4, a, .{ .variant = .outline, .size = .sm }, true);
    return false;
}
pub fn attachment(src: Src, t: *const Tokens, id: usize, a: att_m.Attachment, removable: bool) bool {
    var r = ui.row(src, t, id, .{ .border = t.colors.border, .radius = t.radius.md, .pad = ui.Pad.xy(6, 3), .fill = t.colors.card });
    defer r.deinit();
    const kind = a.kind();
    var kb: [8]u8 = undefined;
    const tag = std.ascii.upperString(&kb, @tagName(kind)[0..@min(3, @tagName(kind).len)]);
    {
        var ic = ui.row(@src(), t, 0, .{ .fill = t.colors.muted, .radius = 4, .pad = ui.Pad.xy(4, 1), .in_row = true });
        defer ic.deinit();
        ui.text(@src(), t, 0, tag, t.colors.muted_foreground, .body, true);
    }
    {
        var c = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(6, 0), .in_row = true });
        defer c.deinit();
        ui.text(@src(), t, 0, a.name, t.colors.foreground, .body, false);
        var sb: [24]u8 = undefined;
        switch (a.status) {
            .ready => ui.muted(@src(), t, 1, a.sizeLabel(&sb), false),
            .uploading => |f| {
                var tr = ui.row(@src(), t, 2, .{ .fill = t.colors.muted, .radius = 2, .min_w = 90, .min_h = 4, .pad = .{} });
                defer tr.deinit();
                ui.rect(@src(), t, 0, .{ .fill = t.colors.primary, .radius = 2, .min_w = 90 * std.math.clamp(f, 0, 1), .min_h = 4 });
            },
            .failed => |msg| ui.text(@src(), t, 3, msg, t.colors.@"error", .body, false),
        }
    }
    if (removable and a.removable()) return ui.iconButton(@src(), t, 2, .x, "Remove attachment", t.colors.muted_foreground, true);
    return false;
}
/// Highlights `ranges` of `text` (search hits, citations); `active` gets the solid tone.
pub fn marked(src: Src, t: *const Tokens, id: usize, s: []const u8, ranges: []const marker_m.Range, active: ?usize) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    var segs: [32]marker_m.Segment = undefined;
    for (marker_m.segments(s.len, ranges, active, &segs), 0..) |seg, i| {
        const part = s[seg.start..seg.end];
        if (seg.marked) {
            const c = ui.toneColor(t, seg.tone);
            var m = ui.row(@src(), t, i, .{ .fill = if (seg.active) c else ui.dim(t, c, 0.3), .radius = 3, .pad = ui.Pad.xy(1, 0), .in_row = true });
            defer m.deinit();
            ui.text(@src(), t, 0, part, if (seg.active) t.colors.background else t.colors.foreground, .body, true);
        } else ui.text(@src(), t, i, part, t.colors.foreground, .body, true);
    }
}
/// Inline status marker (dot + label).
pub fn markerDot(src: Src, t: *const Tokens, id: usize, label: []const u8, tone: style.Tone) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    ui.dot(@src(), t, 0, ui.toneColor(t, tone), 8, true);
    ui.text(@src(), t, 1, label, t.colors.foreground, .body, true);
}
/// Span timeline. `collapsed` is caller-owned (one bool per span); returns true when it changed.
pub fn trace(src: Src, t: *const Tokens, id: usize, spans: []const trace_m.Span, collapsed: []bool, width: f32) bool {
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(6) });
    defer c.deinit();
    const b = trace_m.bounds(spans);
    var vis: [128]u32 = undefined;
    var changed = false;
    for (trace_m.visible(spans, collapsed, &vis)) |si| {
        const s = spans[si];
        var r = ui.row(@src(), t, si, .{ .expand = .horizontal, .pad = ui.Pad.xy(0, 1) });
        defer r.deinit();
        {
            var name = ui.row(@src(), t, 0, .{ .min_w = 180, .pad = .{ .l = 14 * @as(f32, @floatFromInt(s.depth)) }, .in_row = true });
            defer name.deinit();
            const has_kids = si + 1 < spans.len and spans[si + 1].depth > s.depth;
            if (has_kids) {
                if (ui.chevron(@src(), t, 0, !collapsed[si], "Toggle section")) {
                    collapsed[si] = !collapsed[si];
                    changed = true;
                }
            }
            ui.text(@src(), t, 1, s.name, t.colors.foreground, .body, true);
        }
        const bar = trace_m.bar(s, b, 0.01);
        var track = ui.row(@src(), t, 1, .{ .min_w = width, .pad = .{}, .in_row = true });
        ui.rect(@src(), t, 0, .{ .min_w = width * bar.x, .min_h = 1 });
        const color = switch (s.status) {
            .ok => t.colors.chart[0],
            .@"error" => t.colors.@"error",
            .running => t.colors.warning,
        };
        var bx = ui.row(@src(), t, 1, .{ .fill = color, .radius = 3, .min_w = @max(3, width * bar.w), .min_h = 10, .pad = .{}, .in_row = true });
        ui.tooltipFor(&bx, si, "{s}: {d} us", .{ s.name, s.dur_us }, 0);
        bx.deinit();
        track.deinit();
        var db: [24]u8 = undefined;
        ui.muted(@src(), t, 2, ui.fmt(&db, "{d:.1} ms", .{@as(f64, @floatFromInt(s.dur_us)) / 1000.0}), true);
    }
    return changed;
}

/// Pagination model re-exported for Data Table footers built by callers.
pub const Pagination = pagination_m.State;
pub const date = date_m;
