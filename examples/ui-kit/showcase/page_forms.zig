//! Page 1 — Actions & Forms (Button, Button Group, Toggle, Toggle Group, Kbd, Badge, Label,
//! Input, Input Group, Field, Textarea, Checkbox, Switch, Radio Group, Slider, Input OTP,
//! Select, Native Select, Combobox, Date Picker, Questionnaire).
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;
const g = kit.geometry;
const style = kit.style;

pub fn draw(x: *const Ctx) !void {
    const t = x.t;
    const m = t.metrics;
    try x.text(24, 40, "Actions & Forms", t.type.h2, t.colors.foreground);
    try x.text(24, 62, "Native Zig component models + style specs, rendered headlessly from the same display list a DVUI adapter replays.", t.type.muted, t.colors.muted_foreground);

    // Buttons
    var r = try x.section(.{ .x = 24, .y = 80, .w = 660, .h = 150 }, "Button · variants, sizes, states");
    var px = r.x;
    const variants = [_]style.Variant{ .default, .secondary, .outline, .ghost, .destructive, .link };
    const names = [_][]const u8{ "Default", "Secondary", "Outline", "Ghost", "Destructive", "Link" };
    for (variants, names) |v, n| px += try x.buttonAuto(px, r.y + 6, n, v, .{}) + 8;
    px = r.x;
    px += try x.buttonAuto(px, r.y + 48, "Hovered", .default, .{ .hovered = true }) + 8;
    px += try x.buttonAuto(px, r.y + 48, "Focused", .outline, .{ .focused = true }) + 8;
    px += try x.buttonAuto(px, r.y + 48, "Disabled", .default, .{ .disabled = true }) + 8;
    // loading button: spinner + label
    {
        const sp = kit.actions.button.spec(t, .{ .loading = true }, .{});
        const w: f32 = 120;
        try x.d.box(.{ .x = px, .y = r.y + 48, .w = w, .h = sp.height }, sp.paint, sp.radius);
        const a = kit.feedback.spinner.arc(x.now);
        try x.d.push(.{ .arc = .{ .c = .{ .x = px + 18, .y = r.y + 48 + sp.height / 2 }, .r = 6, .start = a.start, .end = a.start + a.sweep, .color = sp.paint.text.withAlpha(sp.paint.opacity), .w = 2 } });
        try x.textL(.{ .x = px + 32, .y = r.y + 48, .w = w, .h = sp.height }, "Saving…", t.type.body, sp.paint.text.withAlpha(sp.paint.opacity));
        px += w + 8;
    }
    // sizes
    px = r.x;
    const sizes = [_]kit.style.Size{ .sm, .default, .lg };
    for (sizes, [_][]const u8{ "Small", "Default", "Large" }) |s, n| {
        const sp = kit.actions.button.spec(t, .{ .variant = .secondary, .size = s }, .{});
        const w = x.width(n, t.type.body) + 2 * sp.pad_x;
        try x.button(.{ .x = px, .y = r.y + 90 + (m.control_h_lg - sp.height) / 2, .w = w, .h = sp.height }, n, .secondary, .{});
        px += w + 8;
    }
    {
        const h = style.height(t, .icon);
        try x.button(.{ .x = px, .y = r.y + 90 + (m.control_h_lg - h) / 2, .w = h, .h = h }, "+", .outline, .{});
        px += h + 16;
    }
    // Button group
    {
        const labels = [_][]const u8{ "Archive", "Report", "Snooze" };
        var widths: [3]f32 = undefined;
        for (labels, 0..) |l, i| widths[i] = x.width(l, t.type.body) + 2 * m.pad_x;
        for (labels, 0..) |l, i| {
            const bx = px + kit.actions.button_group.itemOffset(i, 1, &widths);
            const rr = g.Rect{ .x = bx, .y = r.y + 90 + (m.control_h_lg - m.control_h) / 2, .w = widths[i], .h = m.control_h };
            const c = kit.actions.button_group.corners(i, 3, .horizontal);
            const p = style.control(t, .outline, .{});
            // square inner edges by drawing an unrounded rect when the corner is interior
            try x.d.box(rr, p, if (c.tl and c.tr) t.radius.md else if (c.tl or c.tr) t.radius.md * 0.0 + 2 else 0);
            try x.textC(rr, l, t.type.body, p.text);
        }
    }

    // Toggle, Toggle Group, Kbd, Badge
    r = try x.section(.{ .x = 700, .y = 80, .w = 676, .h = 150 }, "Toggle · Toggle Group · Kbd · Badge");
    {
        var tg = kit.actions.toggle_group.State{};
        tg.activate(.multiple, 0, 3, null);
        tg.activate(.multiple, 2, 3, null);
        const items = [_][]const u8{ "B", "I", "U" };
        for (items, 0..) |it, i| {
            const on = tg.isOn(i);
            const p = kit.actions.toggle.paint(t, .{ .variant = .outline }, .{ .pressed = on }, .{});
            const rr = g.Rect{ .x = r.x + @as(f32, @floatFromInt(i)) * (m.control_h + 4), .y = r.y + 6, .w = m.control_h, .h = m.control_h };
            try x.d.box(rr, p, t.radius.md);
            var ts = t.type.body;
            ts.weight = if (i == 0) .bold else .regular;
            try x.textC(rr, it, ts, p.text);
        }
        var kb: [32]u8 = undefined;
        const sc = kit.actions.kbd.parse("ctrl+shift+k").?;
        var kx = r.x + 130;
        for ([_]kit.actions.kbd.Platform{ .windows, .macos }) |pl| {
            const s = kit.actions.kbd.format(sc, pl, &kb);
            const w = x.width(s, t.type.kbd) + 12;
            const rr = g.Rect{ .x = kx, .y = r.y + 8, .w = w, .h = 22 };
            try x.rect(rr, t.colors.muted, t.colors.border, t.radius.sm);
            try x.textC(rr, s, t.type.kbd, t.colors.muted_foreground);
            kx += w + 10;
        }
        var bx = r.x;
        const bv = [_]kit.data_display.badge.Variant{ .default, .secondary, .outline, .destructive, .success, .warning, .info };
        const bn = [_][]const u8{ "Default", "Secondary", "Outline", "Destructive", "Success", "Warning", "Info" };
        for (bv, bn) |v, n| bx += try x.badge(bx, r.y + 52, n, v) + 6;
        var cb: [8]u8 = undefined;
        _ = try x.badge(bx + 4, r.y + 52, kit.data_display.badge.countLabel(128, 99, &cb), .destructive);
        try x.text(r.x, r.y + 100, "Toggle Group (multiple) keeps B and U pressed; Kbd renders Ctrl+Shift+K per platform.", t.type.muted, t.colors.muted_foreground);
    }

    // Inputs & fields
    r = try x.section(.{ .x = 24, .y = 244, .w = 440, .h = 300 }, "Label · Input · Input Group · Field · Textarea");
    {
        var lb: [48]u8 = undefined;
        try x.text(r.x, r.y + 12, kit.forms.label.render(.{ .text = "Email", .required = true }, &lb), t.type.small, t.colors.foreground);
        try x.input(.{ .x = r.x, .y = r.y + 20, .w = 200, .h = m.control_h }, "name@example.com", true, .{});
        try x.input(.{ .x = r.x + 210, .y = r.y + 20, .w = 206, .h = m.control_h }, "jhoan@zevui", true, .{ .focused = true });
        // field with validation (real rules)
        const rules = [_]kit.forms.field.Rule{ .required, .email };
        var fs = kit.forms.field.State{};
        fs.blur(&rules, "jhoan@zevui");
        try x.input(.{ .x = r.x, .y = r.y + 58, .w = 416, .h = m.control_h }, "jhoan@zevui", false, .{ .invalid = fs.showError() });
        try x.text(r.x, r.y + 58 + m.control_h + 14, fs.err.?.message, t.type.small, t.colors.destructive);
        // password masking via Input model
        var pw = kit.forms.input.State(32){};
        _ = pw.typeText(.{ .type = .password }, "hunter2");
        var mb: [96]u8 = undefined;
        try x.input(.{ .x = r.x, .y = r.y + 110, .w = 200, .h = m.control_h }, pw.display(.{ .type = .password }, &mb), false, .{});
        // input group
        const gr = g.Rect{ .x = r.x + 210, .y = r.y + 110, .w = 206, .h = m.control_h };
        const lay = kit.forms.input_group.layout(t, gr, &.{.{ .kind = .icon, .width = 14 }}, &.{.{ .kind = .kbd, .width = 40 }});
        try x.d.box(gr, style.field(t, .{}), t.radius.md);
        try x.d.push(.{ .circle = .{ .c = .{ .x = lay.leading[0].x + 6, .y = gr.y + gr.h / 2 - 1 }, .r = 4.5, .stroke = t.colors.muted_foreground, .w = 1.4 } });
        try x.textL(lay.input, "Search…", t.type.body, t.colors.muted_foreground);
        try x.rect(.{ .x = lay.trailing[0].x, .y = gr.y + 5, .w = 40, .h = gr.h - 10 }, t.colors.muted, t.colors.border, t.radius.sm);
        try x.textC(.{ .x = lay.trailing[0].x, .y = gr.y + 5, .w = 40, .h = gr.h - 10 }, "Ctrl K", t.type.kbd, t.colors.muted_foreground);
        // textarea with counter
        var ta = kit.forms.textarea.State(256){};
        _ = ta.buf.insert("Zevui renders native components with DVUI.\nThis textarea reports line/col.");
        const rows = kit.forms.textarea.State(256).rows(.{}, ta.lines());
        const th = @as(f32, @floatFromInt(rows)) * t.type.body.line_height + 12;
        const tr = g.Rect{ .x = r.x, .y = r.y + 150, .w = 416, .h = th };
        try x.d.box(tr, style.field(t, .{}), t.radius.md);
        var it = std.mem.splitScalar(u8, ta.text(), '\n');
        var ly = tr.y + 6 + t.type.body.size;
        while (it.next()) |ln| : (ly += t.type.body.line_height) try x.text(tr.x + m.pad_x, ly, ln, t.type.body, t.colors.foreground);
        var cb: [16]u8 = undefined;
        try x.d.label(tr.right() - 8, tr.bottom() - 8, ta.counter(.{ .max_chars = 280 }, &cb).?, t.type.small, t.colors.muted_foreground, .end);
    }

    // Choice controls
    r = try x.section(.{ .x = 478, .y = 244, .w = 420, .h = 300 }, "Checkbox · Switch · Radio Group · Slider");
    {
        var kids = [_]bool{ true, false, true };
        const vals = [_]kit.forms.checkbox.Value{ .unchecked, .checked, kit.forms.checkbox.aggregate(&kids) };
        const labels = [_][]const u8{ "Unchecked", "Checked", "Indeterminate (2/3)" };
        for (vals, labels, 0..) |v, l, i| {
            const cy = r.y + 14 + @as(f32, @floatFromInt(i)) * 26;
            const p = kit.forms.checkbox.paint(t, v, .{ .focused = i == 1 });
            const cr = g.Rect{ .x = r.x, .y = cy - m.checkbox / 2, .w = m.checkbox, .h = m.checkbox };
            try x.d.box(cr, p, 3);
            if (v == .checked) try x.check(cr.x + cr.w / 2, cr.y + cr.h / 2, p.text);
            if (v == .indeterminate) try x.d.push(.{ .line = .{ .a = .{ .x = cr.x + 3, .y = cy }, .b = .{ .x = cr.right() - 3, .y = cy }, .color = p.text, .w = 2 } });
            try x.textL(.{ .x = r.x + 24, .y = cy - 10, .w = 200, .h = 20 }, l, t.type.body, t.colors.foreground);
        }
        for ([_]bool{ true, false }, 0..) |on, i| {
            var s = kit.forms.@"switch".State.init(on);
            _ = &s;
            const tr = g.Rect{ .x = r.x + 220, .y = r.y + 6 + @as(f32, @floatFromInt(i)) * 30, .w = m.switch_w, .h = m.switch_h };
            try x.rect(tr, if (on) t.colors.primary else t.colors.input, null, tr.h / 2);
            const th = kit.forms.@"switch".thumbRect(t, tr, s);
            try x.rect(th, t.colors.background, null, th.h / 2);
            try x.textL(.{ .x = tr.right() + 10, .y = tr.y - 2, .w = 100, .h = tr.h + 4 }, if (on) "Airplane mode" else "Wi-Fi", t.type.body, t.colors.foreground);
        }
        var rg = kit.forms.radio_group.State{};
        const dis = [_]bool{ false, false, true };
        rg.key(.next, 3, &dis);
        rg.key(.next, 3, &dis);
        for ([_][]const u8{ "Compact", "Comfortable", "Spacious (disabled)" }, 0..) |l, i| {
            const cy = r.y + 106 + @as(f32, @floatFromInt(i)) * 24;
            const sel = rg.selected == i;
            const a: u8 = if (dis[i]) 110 else 255;
            try x.d.push(.{ .circle = .{ .c = .{ .x = r.x + 7, .y = cy }, .r = 7, .stroke = (if (sel) t.colors.primary else t.colors.input).withAlpha(a), .w = 1.2 } });
            if (sel) try x.dot(r.x + 7, cy, 3.5, t.colors.primary);
            try x.textL(.{ .x = r.x + 22, .y = cy - 10, .w = 200, .h = 20 }, l, t.type.body, t.colors.foreground.withAlpha(a));
        }
        // range slider
        const so = kit.forms.slider.Options{ .step = 5, .min_distance = 10 };
        var sl = kit.forms.slider.State(2){ .values = .{ 20, 80 } };
        sl.pointer(so, 0.33);
        sl.release();
        const track = g.Rect{ .x = r.x, .y = r.y + 196, .w = 380, .h = m.slider_track };
        try x.rect(track, t.colors.secondary, null, 2);
        const f0 = sl.fraction(so, 0);
        const f1 = sl.fraction(so, 1);
        try x.rect(.{ .x = track.x + f0 * track.w, .y = track.y, .w = (f1 - f0) * track.w, .h = track.h }, t.colors.primary, null, 2);
        for ([_]f32{ f0, f1 }) |f| try x.d.push(.{ .circle = .{ .c = .{ .x = track.x + f * track.w, .y = track.y + 2 }, .r = m.slider_thumb / 2, .fill = t.colors.background, .stroke = t.colors.primary, .w = 1.5 } });
        var vb: [32]u8 = undefined;
        try x.text(r.x, r.y + 226, std.fmt.bufPrint(&vb, "Range: {d} – {d}", .{ sl.values[0], sl.values[1] }) catch "", t.type.muted, t.colors.muted_foreground);
    }

    // OTP + selects
    r = try x.section(.{ .x = 912, .y = 244, .w = 464, .h = 300 }, "Input OTP · Select · Native Select · Combobox · Date Picker");
    {
        var otp = kit.forms.input_otp.Otp(6){ .groups = &.{ 3, 3 } };
        _ = otp.paste("482-9");
        var ox = r.x;
        for (0..6) |i| {
            const sr = g.Rect{ .x = ox, .y = r.y + 4, .w = 34, .h = 38 };
            const active = i == otp.active;
            try x.d.box(sr, style.field(t, .{ .focused = active }), t.radius.md);
            if (otp.slots[i] != 0) try x.textC(sr, &[_]u8{otp.slots[i]}, t.type.h4, t.colors.foreground) else if (active) try x.d.push(.{ .line = .{ .a = .{ .x = sr.x + 17, .y = sr.y + 10 }, .b = .{ .x = sr.x + 17, .y = sr.bottom() - 10 }, .color = t.colors.foreground } });
            ox += 38;
            if (otp.separatorAfter(i)) {
                try x.rect(.{ .x = ox + 2, .y = r.y + 22, .w = 8, .h = 2 }, t.colors.muted_foreground, null, 1);
                ox += 14;
            }
        }
        // select open with highlight
        const opts = [_]kit.forms.select.Option{ .{ .label = "Graphite" }, .{ .label = "Light" }, .{ .label = "Contrast", .disabled = true } };
        var ss = kit.forms.select.State{ .selected = 0 };
        ss.key(.down, &opts, 0);
        ss.key(.down, &opts, 0);
        const trig = g.Rect{ .x = r.x, .y = r.y + 60, .w = 180, .h = m.control_h };
        try x.d.box(trig, style.field(t, .{ .focused = true }), t.radius.md);
        try x.textL(.{ .x = trig.x + m.pad_x, .y = trig.y, .w = 100, .h = trig.h }, opts[ss.selected.?].label, t.type.body, t.colors.foreground);
        try x.chevron(trig.right() - 14, trig.y + trig.h / 2, .down, t.colors.muted_foreground);
        const lr = g.Rect{ .x = trig.x, .y = trig.bottom() + 4, .w = 180, .h = 3 * m.menu_item_h + 8 };
        try x.d.box(lr, style.surface(t, .popover), t.radius.md);
        for (opts, 0..) |o, i| {
            const ir = g.Rect{ .x = lr.x + 4, .y = lr.y + 4 + @as(f32, @floatFromInt(i)) * m.menu_item_h, .w = lr.w - 8, .h = m.menu_item_h };
            if (ss.nav.highlight == i) try x.rect(ir, t.colors.accent, null, t.radius.sm);
            try x.textL(.{ .x = ir.x + 24, .y = ir.y, .w = ir.w, .h = ir.h }, o.label, t.type.body, if (o.disabled) t.colors.muted_foreground else t.colors.foreground);
            if (ss.selected == i) try x.check(ir.x + 10, ir.y + ir.h / 2, t.colors.foreground);
        }
        // native select
        const ns_opts = [_]kit.forms.native_select.Option{ .{ .label = "Lima", .value = "LIM" }, .{ .label = "Cusco", .value = "CUZ" } };
        var ns = kit.forms.native_select.State{};
        _ = ns.selectValue(&ns_opts, "CUZ");
        const nr = g.Rect{ .x = r.x + 196, .y = r.y + 60, .w = 120, .h = m.control_h };
        try x.d.box(nr, style.field(t, .{}), t.radius.md);
        try x.textL(.{ .x = nr.x + m.pad_x, .y = nr.y, .w = 80, .h = nr.h }, ns.selectedLabel(&ns_opts, "City"), t.type.body, t.colors.foreground);
        try x.chevron(nr.right() - 12, nr.y + nr.h / 2, .down, t.colors.muted_foreground);
        // combobox (multiple chips)
        const langs = [_][]const u8{ "Zig", "Kotlin", "Rust", "Python" };
        var cbx = kit.forms.combobox.Combobox(8){ .multiple = true };
        cbx.filter(&langs);
        _ = cbx.enter(&langs);
        cbx.move(.next);
        cbx.move(.next);
        _ = cbx.enter(&langs);
        const cr = g.Rect{ .x = r.x + 196, .y = r.y + 104, .w = 244, .h = m.control_h + 4 };
        try x.d.box(cr, style.field(t, .{}), t.radius.md);
        var chx = cr.x + 4;
        for (langs, 0..) |l, i| if (cbx.isPicked(i)) {
            const w = x.width(l, t.type.small) + 26;
            const chr = g.Rect{ .x = chx, .y = cr.y + 4, .w = w, .h = cr.h - 8 };
            try x.rect(chr, t.colors.secondary, null, t.radius.sm);
            try x.textL(.{ .x = chr.x + 6, .y = chr.y, .w = w, .h = chr.h }, l, t.type.small, t.colors.secondary_foreground);
            try x.textL(.{ .x = chr.right() - 14, .y = chr.y, .w = 10, .h = chr.h }, "×", t.type.small, t.colors.muted_foreground);
            chx += w + 4;
        };
        try x.textL(.{ .x = chx + 4, .y = cr.y, .w = 80, .h = cr.h }, "Add…", t.type.body, t.colors.muted_foreground);
        // date picker trigger
        var dp = kit.forms.date_picker.State.init(.{ .year = 2026, .month = 12, .day = 26 });
        const dro = kit.data_display.calendar.Options{ .mode = .range };
        dp.toggle();
        dp.pick(dro, .{ .year = 2026, .month = 12, .day = 14 });
        dp.pick(dro, .{ .year = 2026, .month = 12, .day = 24 });
        var lb: [64]u8 = undefined;
        const dr = g.Rect{ .x = r.x + 196, .y = r.y + 152, .w = 244, .h = m.control_h };
        try x.d.box(dr, style.control(t, .outline, .{}), t.radius.md);
        try x.textL(.{ .x = dr.x + 30, .y = dr.y, .w = 200, .h = dr.h }, kit.forms.date_picker.label(dp, dro, &lb, "Pick a date"), t.type.body, t.colors.foreground);
        try x.rect(.{ .x = dr.x + 10, .y = dr.y + 8, .w = 12, .h = 12 }, .{ .r = 0, .g = 0, .b = 0, .a = 0 }, t.colors.muted_foreground, 2);
        // questionnaire progress
        const qs = [_]kit.forms.questionnaire.Question{ .{ .prompt = "Use Zig?", .kind = .yes_no }, .{ .prompt = "Version?", .kind = .single, .options = &.{ "0.16", "0.17" }, .when_q = 0, .when_v = 1 }, .{ .prompt = "Rate DVUI", .kind = .rating } };
        var qz = kit.forms.questionnaire.State(3){};
        qz.answer(.{ .yes_no = true });
        _ = qz.next(&qs);
        qz.answer(.{ .choice = 1 });
        _ = qz.next(&qs);
        try x.text(r.x, r.y + 214, "Questionnaire · step 3/3 · Rate DVUI", t.type.small, t.colors.foreground);
        for (0..5) |i| {
            const on = i < 4;
            try x.text(r.x + @as(f32, @floatFromInt(i)) * 22, r.y + 244, "★", .{ .size = 20, .line_height = 22 }, if (on) t.colors.warning else t.colors.muted);
        }
        const pr = g.Rect{ .x = r.x + 130, .y = r.y + 234, .w = 300, .h = 6 };
        try x.rect(pr, t.colors.secondary, null, 3);
        try x.rect(.{ .x = pr.x, .y = pr.y, .w = pr.w * qz.progress(&qs), .h = 6 }, t.colors.primary, null, 3);
    }

    // Typography strip using real wrapping
    r = try x.section(.{ .x = 24, .y = 558, .w = 1352, .h = 120 }, "Typography (word-wrap via Typography.wrap)");
    {
        try x.text(r.x, r.y + 22, "The Joke Tax Chronicles", t.type.h3, t.colors.foreground);
        const para = "Once upon a time, in a far-off land, there was a very lazy king who spent all day lounging on his throne. One day, his advisors came to him with a problem: the kingdom was running out of money.";
        var lines: [8]kit.data_display.typography.Line = undefined;
        const ls = kit.data_display.typography.wrap(para, 640, t.type.body.size, kit.data_display.typography.monoMeasure, null, &lines);
        for (ls, 0..) |l, i| try x.text(r.x, r.y + 46 + @as(f32, @floatFromInt(i)) * t.type.body.line_height, para[l.start..l.end], t.type.body, t.colors.foreground);
        try x.d.push(.{ .line = .{ .a = .{ .x = r.x + 700, .y = r.y + 6 }, .b = .{ .x = r.x + 700, .y = r.y + 70 }, .color = t.colors.border, .w = 2 } });
        try x.text(r.x + 714, r.y + 30, "“After all,” he said, “everyone enjoys a good joke.”", t.type.body, t.colors.muted_foreground);
        try x.text(r.x + 714, r.y + 56, "Inline code: zig build test -Doptimize=ReleaseSafe", t.type.code, t.colors.foreground);
    }
}
