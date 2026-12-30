//! Page 2 — Data display & feedback (Calendar, Data Table, Table, Pagination, Chart, Avatar,
//! Progress, Skeleton, Spinner, Alert, Toast, Code Block, Marker, Trace, Attachment, Empty, Item).
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;
const g = kit.geometry;
const style = kit.style;
const dd = kit.data_display;

const Person = struct { name: []const u8, role: []const u8, age: u32, status: []const u8 };
fn pName(r: *const Person, _: []u8) []const u8 {
    return r.name;
}
fn pRole(r: *const Person, _: []u8) []const u8 {
    return r.role;
}
fn pAge(r: *const Person, b: []u8) []const u8 {
    return std.fmt.bufPrint(b, "{d}", .{r.age}) catch "";
}
fn pStatus(r: *const Person, _: []u8) []const u8 {
    return r.status;
}
fn cAge(a: *const Person, b: *const Person) std.math.Order {
    return std.math.order(a.age, b.age);
}

pub fn draw(x: *const Ctx) !void {
    const t = x.t;
    const m = t.metrics;
    try x.text(24, 40, "Data Display & Feedback", t.type.h2, t.colors.foreground);

    // Calendar
    var r = try x.section(.{ .x = 24, .y = 60, .w = 300, .h = 300 }, "Calendar · range mode");
    {
        const o = dd.calendar.Options{ .mode = .range, .today = .{ .year = 2026, .month = 12, .day = 26 }, .disabled_weekdays = 0 };
        var cs = dd.calendar.State.init(.{ .year = 2026, .month = 12, .day = 1 });
        _ = cs.select(o, .{ .year = 2026, .month = 12, .day = 14 });
        _ = cs.select(o, .{ .year = 2026, .month = 12, .day = 24 });
        try x.textC(.{ .x = r.x, .y = r.y, .w = r.w, .h = 20 }, "December 2026", t.type.small, t.colors.foreground);
        try x.chevron(r.x + 8, r.y + 10, .left, t.colors.muted_foreground);
        try x.chevron(r.right() - 8, r.y + 10, .right, t.colors.muted_foreground);
        const heads = [_][]const u8{ "Mo", "Tu", "We", "Th", "Fr", "Sa", "Su" };
        const cw = r.w / 7;
        for (heads, 0..) |h, i| try x.textC(.{ .x = r.x + @as(f32, @floatFromInt(i)) * cw, .y = r.y + 24, .w = cw, .h = 18 }, h, t.type.small, t.colors.muted_foreground);
        const grid = cs.grid(o, 0);
        for (grid.cells, 0..) |day, i| {
            const col: f32 = @floatFromInt(i % 7);
            const row: f32 = @floatFromInt(i / 7);
            const cr = g.Rect{ .x = r.x + col * cw + 2, .y = r.y + 46 + row * 36, .w = cw - 4, .h = 32 };
            const st = cs.dayState(o, day, cs.month);
            if (st.in_range and !st.selected) try x.rect(.{ .x = r.x + col * cw, .y = cr.y, .w = cw, .h = cr.h }, t.colors.accent, null, 0);
            if (st.selected) try x.rect(cr, t.colors.primary, null, t.radius.md);
            if (st.today and !st.selected) try x.rect(cr, .{ .r = 0, .g = 0, .b = 0, .a = 0 }, t.colors.ring, t.radius.md);
            var b: [4]u8 = undefined;
            const fg = if (st.selected) t.colors.primary_foreground else if (st.outside) t.colors.muted_foreground.withAlpha(120) else t.colors.foreground;
            try x.textC(cr, std.fmt.bufPrint(&b, "{d}", .{day.day}) catch "", t.type.body, fg);
        }
    }

    // Data table (real engine: sort by age desc, filter none, page 1 of 2) + pagination
    r = try x.section(.{ .x = 338, .y = 60, .w = 560, .h = 300 }, "Data Table · Table · Pagination");
    {
        const rows = [_]Person{
            .{ .name = "Alida Muro", .role = "Engineer", .age = 31, .status = "Active" },
            .{ .name = "Luis Quispe", .role = "Designer", .age = 27, .status = "Invited" },
            .{ .name = "Carolina Almestar", .role = "PM", .age = 35, .status = "Active" },
            .{ .name = "Mauricio Flores", .role = "Engineer", .age = 29, .status = "Suspended" },
            .{ .name = "Gonzalo Quijano", .role = "QA", .age = 41, .status = "Active" },
            .{ .name = "Angie Quispe", .role = "Analyst", .age = 24, .status = "Active" },
            .{ .name = "Ronald Hidalgo", .role = "Engineer", .age = 38, .status = "Invited" },
        };
        const T = dd.data_table.DataTable(Person);
        const cols = [_]T.Column{
            .{ .id = "name", .header = "Name", .text = pName, .layout = .{ .header = "Name", .width = .{ .flex = 2 } } },
            .{ .id = "role", .header = "Role", .text = pRole, .layout = .{ .header = "Role", .width = .{ .flex = 1.2 } } },
            .{ .id = "age", .header = "Age", .text = pAge, .compare = cAge, .layout = .{ .header = "Age", .width = .{ .fixed = 60 }, .@"align" = .right } },
            .{ .id = "status", .header = "Status", .text = pStatus, .layout = .{ .header = "Status", .width = .{ .flex = 1 } } },
        };
        var tbl = try T.init(x.d.gpa, &rows, &cols);
        defer tbl.deinit(x.d.gpa);
        try tbl.toggleSort(x.d.gpa, 2, false);
        try tbl.toggleSort(x.d.gpa, 2, false); // desc
        tbl.page.page_size = 5;
        tbl.selection.select(tbl.view.items[1]);
        var lc: [4]dd.table.Column = undefined;
        for (cols, 0..) |c, i| lc[i] = c.layout;
        var widths: [4]f32 = undefined;
        dd.table.layoutColumns(&lc, r.w - 28, &widths);
        // header
        var cx = r.x + 28;
        try x.rect(.{ .x = r.x + 6, .y = r.y + 7, .w = m.checkbox, .h = m.checkbox }, t.colors.primary, t.colors.primary, 3);
        try x.d.push(.{ .line = .{ .a = .{ .x = r.x + 9, .y = r.y + 14 }, .b = .{ .x = r.x + 17, .y = r.y + 14 }, .color = t.colors.primary_foreground, .w = 2 } });
        for (cols, 0..) |c, i| {
            const al: kit.render.display_list.Anchor = if (lc[i].@"align" == .right) .end else .start;
            const hr = g.Rect{ .x = cx + 6, .y = r.y, .w = widths[i] - 12, .h = 28 };
            var hb: [24]u8 = undefined;
            const arrow = if (tbl.sortDir(@intCast(i))) |sd| (if (sd == .desc) " ↓" else " ↑") else "";
            try x.d.labelIn(hr, std.fmt.bufPrint(&hb, "{s}{s}", .{ c.header, arrow }) catch "", t.type.small, t.colors.muted_foreground, al);
            cx += widths[i];
        }
        try x.hline(r.x, r.right(), r.y + 28);
        for (tbl.pageRows(), 0..) |ri, k| {
            const y = r.y + 28 + @as(f32, @floatFromInt(k)) * m.row_h;
            const sel = tbl.selection.isSelected(ri);
            if (sel) try x.rect(.{ .x = r.x, .y = y, .w = r.w, .h = m.row_h }, t.colors.muted, null, 0);
            const cb = g.Rect{ .x = r.x + 6, .y = y + (m.row_h - m.checkbox) / 2, .w = m.checkbox, .h = m.checkbox };
            try x.d.box(cb, kit.forms.checkbox.paint(t, if (sel) .checked else .unchecked, .{}), 3);
            if (sel) try x.check(cb.x + cb.w / 2, cb.y + cb.h / 2, t.colors.primary_foreground);
            cx = r.x + 28;
            var scratch: [32]u8 = undefined;
            for (cols, 0..) |c, i| {
                const al: kit.render.display_list.Anchor = if (lc[i].@"align" == .right) .end else .start;
                const s = c.text(&rows[ri], &scratch);
                const cr = g.Rect{ .x = cx + 6, .y = y, .w = widths[i] - 12, .h = m.row_h };
                if (i == 3) {
                    const v: dd.badge.Variant = if (std.mem.eql(u8, s, "Active")) .success else if (std.mem.eql(u8, s, "Invited")) .info else .warning;
                    _ = try x.badge(cr.x, y + (m.row_h - dd.badge.height(t)) / 2, s, v);
                } else try x.d.labelIn(cr, s, t.type.body, t.colors.foreground, al);
                cx += widths[i];
            }
            try x.hline(r.x, r.right(), y + m.row_h);
        }
        // pagination
        var pb: [16]kit.navigation.pagination.Item = undefined;
        const items = kit.navigation.pagination.items(tbl.page.page, tbl.page.pages(), 1, &pb);
        var px = r.right() - 8;
        const py = r.y + 28 + 5 * m.row_h + 14;
        var info: [48]u8 = undefined;
        const rg = tbl.page.range();
        try x.text(r.x, py + 18, std.fmt.bufPrint(&info, "Rows {d}–{d} of {d} · 1 selected", .{ rg[0] + 1, rg[1], tbl.view.items.len }) catch "", t.type.muted, t.colors.muted_foreground);
        var k: usize = items.len;
        while (k > 0) {
            k -= 1;
            var nb: [8]u8 = undefined;
            const s = switch (items[k]) {
                .page => |p| std.fmt.bufPrint(&nb, "{d}", .{p + 1}) catch "",
                .ellipsis => "…",
            };
            const active = items[k] == .page and items[k].page == tbl.page.page;
            px -= m.control_h + 4;
            try x.button(.{ .x = px, .y = py, .w = m.control_h, .h = m.control_h }, s, if (active) .outline else .ghost, .{});
        }
        _ = try x.buttonAuto(px - 80, py, "‹ Prev", .ghost, .{ .disabled = !tbl.page.hasPrev() });
    }

    // Chart
    r = try x.section(.{ .x = 912, .y = 60, .w = 464, .h = 300 }, "Chart · bar (grouped) + line + donut");
    {
        const desktop = [_]f32{ 186, 305, 237, 73, 209, 214 };
        const mobile = [_]f32{ 80, 200, 120, 190, 130, 140 };
        const series = [_]dd.chart.Series{ .{ .name = "Desktop", .values = &desktop, .color_index = 0 }, .{ .name = "Mobile", .values = &mobile, .color_index = 1 } };
        const ext = dd.chart.extent(&series, false);
        const sc = dd.chart.niceScale(ext[0], ext[1], 5, true);
        const plot = g.Rect{ .x = r.x + 34, .y = r.y + 10, .w = 260, .h = 200 };
        var tb: [12]f32 = undefined;
        for (sc.ticks(&tb)) |tv| {
            const y = sc.map(tv, plot.bottom(), plot.y);
            try x.d.push(.{ .line = .{ .a = .{ .x = plot.x, .y = y }, .b = .{ .x = plot.right(), .y = y }, .color = t.colors.border, .dash = true } });
            var lb: [8]u8 = undefined;
            try x.d.label(plot.x - 6, y + 4, std.fmt.bufPrint(&lb, "{d}", .{tv}) catch "", t.type.small, t.colors.muted_foreground, .end);
        }
        var rb: [16]g.Rect = undefined;
        const bars = dd.chart.bars(&series, plot, sc, false, 0.3, &rb);
        for (bars, 0..) |b, i| try x.rect(b, t.colors.chart[i % 2], null, 3);
        const months = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun" };
        for (months, 0..) |mo, i| try x.textC(.{ .x = plot.x + @as(f32, @floatFromInt(i)) * plot.w / 6, .y = plot.bottom() + 2, .w = plot.w / 6, .h = 18 }, mo, t.type.small, t.colors.muted_foreground);
        // line overlay of totals
        var tot: [6]f32 = undefined;
        for (&tot, desktop, mobile) |*v, a, b| v.* = (a + b) / 2;
        const lp = g.Rect{ .x = plot.x + plot.w / 12, .y = plot.y, .w = plot.w - plot.w / 6, .h = plot.h };
        var pts: [6]g.Point = undefined;
        const ps = dd.chart.points(&tot, lp, sc, &pts);
        try x.d.push(.{ .polyline = .{ .pts = try x.d.dupePoints(ps), .color = t.colors.chart[2].mix(t.colors.foreground, 0.3), .w = 2 } });
        for (ps) |p| try x.dot(p.x, p.y, 3, t.colors.chart[2].mix(t.colors.foreground, 0.3));
        // donut
        var sl: [4]dd.chart.Slice = undefined;
        const slices = dd.chart.slices(&.{ 275, 200, 187, 173 }, &sl);
        const c = g.Point{ .x = r.right() - 70, .y = r.y + 80 };
        for (slices, 0..) |s, i| try x.d.push(.{ .arc = .{ .c = c, .r = 52, .start = s.start, .end = s.end, .color = t.colors.chart[i], .fill = true } });
        try x.dot(c.x, c.y, 30, t.colors.card);
        try x.textC(.{ .x = c.x - 30, .y = c.y - 12, .w = 60, .h = 18 }, "835", t.type.h4, t.colors.foreground);
        try x.textC(.{ .x = c.x - 30, .y = c.y + 4, .w = 60, .h = 16 }, "visitors", t.type.small, t.colors.muted_foreground);
        for (series, 0..) |s, i| {
            const ly = r.y + 160 + @as(f32, @floatFromInt(i)) * 20;
            try x.rect(.{ .x = r.right() - 120, .y = ly - 8, .w = 10, .h = 10 }, t.colors.chart[i], null, 2);
            try x.text(r.right() - 104, ly, s.name, t.type.small, t.colors.foreground);
        }
    }

    // Feedback row
    r = try x.section(.{ .x = 24, .y = 374, .w = 440, .h = 312 }, "Alert · Progress · Skeleton · Spinner · Avatar");
    {
        const vs = [_]kit.feedback.alert.Variant{ .info, .success, .destructive };
        const msgs = [_][]const u8{ "Heads up! Registry snapshot regenerated.", "Installed 12 components (offline).", "Checksum mismatch in button.zig." };
        for (vs, msgs, 0..) |v, msg, i| {
            const ar = g.Rect{ .x = r.x, .y = r.y + @as(f32, @floatFromInt(i)) * 40, .w = r.w, .h = 34 };
            const p = kit.feedback.alert.paint(t, v);
            try x.d.box(ar, p, t.radius.md);
            try x.dot(ar.x + 14, ar.y + 17, 4, p.text);
            try x.textL(.{ .x = ar.x + 28, .y = ar.y, .w = ar.w, .h = ar.h }, msg, t.type.body, p.text);
        }
        var ps = kit.feedback.progress.State{};
        ps.set(0.62, 0);
        ps.shown.snap(0.62);
        const pr = g.Rect{ .x = r.x, .y = r.y + 132, .w = 330, .h = 8 };
        try x.rect(pr, t.colors.secondary, null, 4);
        try x.rect(.{ .x = pr.x, .y = pr.y, .w = pr.w * ps.shown.value(), .h = 8 }, t.colors.primary, null, 4);
        var lb: [8]u8 = undefined;
        try x.text(pr.right() + 10, pr.y + 8, ps.label(&lb), t.type.small, t.colors.foreground);
        // skeleton
        try x.d.push(.{ .circle = .{ .c = .{ .x = r.x + 20, .y = r.y + 178 }, .r = 20, .fill = kit.feedback.skeleton.pulse(t, 0) } });
        for (0..3) |i| try x.rect(.{ .x = r.x + 52, .y = r.y + 162 + @as(f32, @floatFromInt(i)) * 14, .w = kit.feedback.skeleton.lineWidth(i, 3, 220), .h = 9 }, kit.feedback.skeleton.pulse(t, 0), null, 4);
        // spinners
        for ([_]kit.feedback.spinner.Size{ .sm, .default, .lg }, 0..) |sz, i| {
            const d = kit.feedback.spinner.diameter(t, sz);
            const a = kit.feedback.spinner.arc(x.now + i * 200);
            try x.d.push(.{ .arc = .{ .c = .{ .x = r.x + 310 + @as(f32, @floatFromInt(i)) * 34, .y = r.y + 178 }, .r = d / 2, .start = a.start, .end = a.start + a.sweep, .color = t.colors.foreground, .w = 2 } });
        }
        // avatar group
        const names = [_][]const u8{ "Andrea Alba", "Katherine La Torre", "Jhoan Vergara", "Luz Mimbela", "Sarely Huaman", "Jose Rebatta" };
        const grp = dd.avatar.group(names.len, 5);
        for (0..grp.shown) |i| {
            const cxp = r.x + 16 + dd.avatar.groupX(i, .default);
            try x.d.push(.{ .circle = .{ .c = .{ .x = cxp, .y = r.y + 240 }, .r = 16, .fill = dd.avatar.fallbackColor(t, names[i]), .stroke = t.colors.card, .w = 2 } });
            var ib: [8]u8 = undefined;
            try x.textC(.{ .x = cxp - 16, .y = r.y + 224, .w = 32, .h = 32 }, dd.avatar.initials(.{ .name = names[i] }, &ib), t.type.small, Color.hex(0xffffff));
        }
        const ox = r.x + 16 + dd.avatar.groupX(grp.shown, .default);
        try x.d.push(.{ .circle = .{ .c = .{ .x = ox, .y = r.y + 240 }, .r = 16, .fill = t.colors.muted, .stroke = t.colors.card, .w = 2 } });
        var ob: [8]u8 = undefined;
        try x.textC(.{ .x = ox - 16, .y = r.y + 224, .w = 32, .h = 32 }, std.fmt.bufPrint(&ob, "+{d}", .{grp.overflow}) catch "", t.type.small, t.colors.foreground);
        try x.dot(r.x + 16 + 11, r.y + 240 + 11, 4, dd.avatar.presenceColor(t, .online).?);
    }

    // Code block + marker + trace
    r = try x.section(.{ .x = 478, .y = 374, .w = 470, .h = 312 }, "Code Block · Marker · Trace");
    {
        const src = "const kit = @import(\"zevui_ui_kit\");\npub fn main() !void {\n    // compose a dialog\n    var s = kit.overlays.dialog.State{};\n    s.open(); _ = 42;\n}";
        const cb = g.Rect{ .x = r.x, .y = r.y, .w = r.w, .h = 116 };
        try x.rect(cb, t.colors.muted.mix(t.colors.background, 0.4), t.colors.border, t.radius.md);
        var it = std.mem.splitScalar(u8, src, '\n');
        var ln: u32 = 1;
        var tok: [48]dd.code_block.Token = undefined;
        while (it.next()) |line| : (ln += 1) {
            const y = cb.y + 4 + @as(f32, @floatFromInt(ln)) * 18;
            if (dd.code_block.isHighlighted(.{ .highlight = &.{4} }, ln)) try x.rect(.{ .x = cb.x + 1, .y = y - 13, .w = cb.w - 2, .h = 18 }, t.colors.info.withAlpha(40), null, 0);
            var nb: [4]u8 = undefined;
            try x.d.label(cb.x + 22, y, std.fmt.bufPrint(&nb, "{d}", .{ln}) catch "", t.type.code, t.colors.muted_foreground, .end);
            var px = cb.x + 34;
            for (dd.code_block.tokenizeLine(.zig, line, &tok)) |tk| {
                const s = line[tk.start .. tk.start + tk.len];
                const col = switch (tk.kind) {
                    .keyword => t.colors.chart[4],
                    .string => t.colors.success,
                    .comment => t.colors.muted_foreground,
                    .number => t.colors.warning,
                    .builtin => t.colors.info,
                    .type_name => t.colors.chart[3],
                    else => t.colors.foreground,
                };
                try x.text(px, y, s, t.type.code, col);
                px += x.width(s, t.type.code);
            }
        }
        // marker
        const sentence = "Zevui keeps Zig components native; zig code stays editable.";
        var rb: [8]dd.marker.Range = undefined;
        const hits = dd.marker.find(sentence, "zig", &rb);
        var sb: [16]dd.marker.Segment = undefined;
        var mx = r.x;
        const my = r.y + 146;
        for (dd.marker.segments(sentence.len, hits, 0, &sb)) |sg| {
            const s = sentence[sg.start..sg.end];
            const w = x.width(s, t.type.body);
            if (sg.marked) try x.rect(.{ .x = mx - 1, .y = my - 13, .w = w + 2, .h = 18 }, if (sg.active) t.colors.warning.withAlpha(170) else t.colors.warning.withAlpha(70), null, 3);
            try x.text(mx, my, s, t.type.body, t.colors.foreground);
            mx += w;
        }
        // trace waterfall
        const spans = [_]dd.trace.Span{
            .{ .name = "POST /chat", .start_us = 0, .dur_us = 1800, .depth = 0 },
            .{ .name = "auth.verify", .start_us = 40, .dur_us = 120, .depth = 1 },
            .{ .name = "retrieval.search", .start_us = 200, .dur_us = 520, .depth = 1 },
            .{ .name = "llm.generate", .start_us = 760, .dur_us = 980, .depth = 1 },
            .{ .name = "tool.read_file", .start_us = 900, .dur_us = 160, .depth = 2, .status = .@"error" },
        };
        const b = dd.trace.bounds(&spans);
        for (spans, 0..) |sp, i| {
            const y = r.y + 166 + @as(f32, @floatFromInt(i)) * 22;
            try x.text(r.x + @as(f32, @floatFromInt(sp.depth)) * 10, y + 14, sp.name, t.type.small, t.colors.foreground);
            const bar = dd.trace.bar(sp, b, 0.01);
            const tr = g.Rect{ .x = r.x + 150, .y = y + 4, .w = r.w - 150, .h = 14 };
            try x.rect(.{ .x = tr.x + bar.x * tr.w, .y = tr.y, .w = bar.w * tr.w, .h = tr.h }, if (sp.status == .@"error") t.colors.destructive else t.colors.chart[@intCast(sp.depth)], null, 3);
        }
    }

    // Attachments, empty, toast
    r = try x.section(.{ .x = 962, .y = 374, .w = 414, .h = 312 }, "Attachment · Empty · Toast · Item");
    {
        const atts = [_]dd.attachment.Attachment{ .{ .name = "report.xlsx", .size = 248_000 }, .{ .name = "diagram.png", .size = 1_400_000, .status = .{ .uploading = 0.45 } } };
        for (atts, 0..) |a, i| {
            const ar = g.Rect{ .x = r.x + @as(f32, @floatFromInt(i)) * 196, .y = r.y, .w = 188, .h = 42 };
            try x.d.box(ar, style.surface(t, .card), t.radius.md);
            try x.rect(.{ .x = ar.x + 6, .y = ar.y + 6, .w = 30, .h = 30 }, t.colors.muted, null, t.radius.sm);
            try x.textC(.{ .x = ar.x + 6, .y = ar.y + 6, .w = 30, .h = 30 }, extUpper(a.name), t.type.small, t.colors.muted_foreground);
            try x.text(ar.x + 44, ar.y + 18, a.name, t.type.small, t.colors.foreground);
            var sb: [16]u8 = undefined;
            try x.text(ar.x + 44, ar.y + 34, a.sizeLabel(&sb), t.type.small, t.colors.muted_foreground);
            switch (a.status) {
                .uploading => |p| {
                    try x.rect(.{ .x = ar.x + 110, .y = ar.y + 29, .w = 70, .h = 4 }, t.colors.secondary, null, 2);
                    try x.rect(.{ .x = ar.x + 110, .y = ar.y + 29, .w = 70 * p, .h = 4 }, t.colors.primary, null, 2);
                },
                else => {},
            }
        }
        const er = g.Rect{ .x = r.x, .y = r.y + 50, .w = r.w, .h = 104 };
        try x.d.push(.{ .rect = .{ .r = er, .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .stroke = t.colors.border, .radius = t.radius.lg } });
        const el = dd.empty.layout(t, er, .{ .title = "No components installed", .description = "Run zevui add button card", .actions = 1, .media = .icon }, 1);
        try x.rect(el.media.?.inset(6), t.colors.muted, null, t.radius.md);
        try x.textC(.{ .x = er.x, .y = el.title_y, .w = er.w, .h = t.type.h4.line_height }, "No components installed", t.type.body, t.colors.foreground);
        try x.textC(.{ .x = er.x, .y = el.desc_y, .w = er.w, .h = t.type.muted.line_height }, "Run zevui add button card", t.type.muted, t.colors.muted_foreground);
        // toast stack
        var toaster = kit.feedback.toast.Toaster(4){};
        _ = toaster.push(.{ .title = "Event created", .kind = .success }, 0);
        _ = toaster.push(.{ .title = "Uploading diagram.png", .kind = .loading }, 0);
        const vis = toaster.visible();
        for (vis, 0..) |ts, i| {
            const depth: f32 = @floatFromInt(vis.len - 1 - i);
            const tr = g.Rect{ .x = r.x + depth * 8, .y = r.y + 172 - depth * 8, .w = r.w - depth * 16, .h = 44 };
            try x.d.box(tr, style.surface(t, .popover), t.radius.lg);
            try x.statusDot(tr.x + 16, tr.y + 22, kit.feedback.toast.tone(ts.kind));
            try x.textL(.{ .x = tr.x + 30, .y = tr.y, .w = tr.w, .h = tr.h }, ts.title, t.type.body, t.colors.foreground);
            if (i == vis.len - 1) _ = try x.buttonAuto(tr.right() - 70, tr.y + 8, "Undo", .outline, .{});
        }
        // items
        const ir = g.Rect{ .x = r.x, .y = r.y + 228, .w = r.w, .h = 44 };
        const sl = kit.layout.item.layout(t, ir, .{ .variant = .outline, .media_w = 28, .actions_w = 64 }, .{});
        try x.d.box(ir, sl.paint, sl.radius);
        try x.rect(.{ .x = sl.media.x, .y = ir.y + 8, .w = 28, .h = 28 }, t.colors.chart[1], null, t.radius.sm);
        try x.text(sl.content.x, ir.y + 19, "Two-factor authentication", t.type.small, t.colors.foreground);
        try x.text(sl.content.x, ir.y + 35, "Verify via email or phone.", t.type.small, t.colors.muted_foreground);
        try x.button(.{ .x = sl.actions.x, .y = ir.y + 8, .w = 64, .h = 28 }, "Enable", .outline, .{});
    }
}
const Color = kit.Color;

var ext_buf: [8]u8 = undefined;
fn extUpper(name: []const u8) []const u8 {
    const dot = std.mem.lastIndexOfScalar(u8, name, '.') orelse return "FILE";
    const e = name[dot + 1 ..];
    const n = @min(e.len, ext_buf.len);
    for (e[0..n], 0..) |c, i| ext_buf[i] = std.ascii.toUpper(c);
    return ext_buf[0..n];
}
