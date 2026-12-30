//! Shared drawing context + small painters for the headless showcase.
const std = @import("std");
const kit = @import("zevui_ui_kit");
const g = kit.geometry;
const dl = kit.render.display_list;
const style = kit.style;
const Color = kit.Color;

pub const Ctx = struct {
    d: *dl.DisplayList,
    t: *const kit.Tokens,
    now: u64 = 1_200,

    pub fn c(x: *const Ctx) *const kit.tokens.SemanticColors {
        return &x.t.colors;
    }
    pub fn text(x: *const Ctx, px: f32, py: f32, s: []const u8, ts: kit.tokens.TextStyle, col: Color) !void {
        try x.d.label(px, py, s, ts, col, .start);
    }
    pub fn textC(x: *const Ctx, r: g.Rect, s: []const u8, ts: kit.tokens.TextStyle, col: Color) !void {
        try x.d.labelIn(r, s, ts, col, .middle);
    }
    pub fn textL(x: *const Ctx, r: g.Rect, s: []const u8, ts: kit.tokens.TextStyle, col: Color) !void {
        try x.d.labelIn(r, s, ts, col, .start);
    }
    pub fn rect(x: *const Ctx, r: g.Rect, fill: Color, stroke: ?Color, radius: f32) !void {
        try x.d.push(.{ .rect = .{ .r = r, .fill = fill, .stroke = stroke, .radius = radius } });
    }
    pub fn hline(x: *const Ctx, x0: f32, x1: f32, y: f32) !void {
        try x.d.push(.{ .line = .{ .a = .{ .x = x0, .y = y }, .b = .{ .x = x1, .y = y }, .color = x.t.colors.border } });
    }
    pub fn width(x: *const Ctx, s: []const u8, ts: kit.tokens.TextStyle) f32 {
        _ = x;
        return dl.approxTextWidth(s, ts.size, ts.mono);
    }
    /// Section card with a component title; returns the content rect.
    pub fn section(x: *const Ctx, r: g.Rect, title: []const u8) !g.Rect {
        try x.d.box(r, style.surface(x.t, .card), x.t.radius.lg);
        try x.text(r.x + 12, r.y + 20, title, x.t.type.small, x.t.colors.muted_foreground);
        return .{ .x = r.x + 12, .y = r.y + 30, .w = r.w - 24, .h = r.h - 40 };
    }
    pub fn button(x: *const Ctx, r: g.Rect, s: []const u8, v: style.Variant, i: style.Interaction) !void {
        const sp = kit.actions.button.spec(x.t, .{ .variant = v }, i);
        try x.d.box(r, sp.paint, sp.radius);
        var ts = x.t.type.body;
        ts.weight = .medium;
        try x.d.push(.{ .text = .{ .x = r.x + r.w / 2, .y = r.y + r.h / 2 + ts.size * 0.35, .s = try x.d.dupe(s), .size = ts.size, .color = sp.paint.text.withAlpha(sp.paint.opacity), .weight = 500, .anchor = .middle, .underline = sp.paint.underline } });
    }
    pub fn buttonAuto(x: *const Ctx, px: f32, py: f32, s: []const u8, v: style.Variant, i: style.Interaction) !f32 {
        const w = x.width(s, x.t.type.body) + 2 * x.t.metrics.pad_x + 4;
        try x.button(.{ .x = px, .y = py, .w = w, .h = x.t.metrics.control_h }, s, v, i);
        return w;
    }
    pub fn badge(x: *const Ctx, px: f32, py: f32, s: []const u8, v: kit.data_display.badge.Variant) !f32 {
        const p = kit.data_display.badge.paint(x.t, v);
        const w = x.width(s, x.t.type.small) + 14;
        const h = kit.data_display.badge.height(x.t);
        try x.d.box(.{ .x = px, .y = py, .w = w, .h = h }, p, h / 2);
        try x.textC(.{ .x = px, .y = py, .w = w, .h = h }, s, x.t.type.small, p.text);
        return w;
    }
    pub fn toneColor(x: *const Ctx, tn: style.Tone) Color {
        return style.tone(x.t, tn, false).text;
    }
    pub fn dot(x: *const Ctx, px: f32, py: f32, r: f32, col: Color) !void {
        try x.d.push(.{ .circle = .{ .c = .{ .x = px, .y = py }, .r = r, .fill = col } });
    }
    pub fn input(x: *const Ctx, r: g.Rect, s: []const u8, placeholder: bool, i: style.Interaction) !void {
        try x.d.box(r, style.field(x.t, i), x.t.radius.md);
        try x.textL(.{ .x = r.x + x.t.metrics.pad_x, .y = r.y, .w = r.w, .h = r.h }, s, x.t.type.body, if (placeholder) x.t.colors.muted_foreground else x.t.colors.foreground);
        if (i.focused and !placeholder) {
            const cx = r.x + x.t.metrics.pad_x + x.width(s, x.t.type.body) + 1;
            try x.d.push(.{ .line = .{ .a = .{ .x = cx, .y = r.y + 6 }, .b = .{ .x = cx, .y = r.bottom() - 6 }, .color = x.t.colors.foreground, .w = 1.2 } });
        }
    }
    pub const Dir = enum { down, up, left, right };
    pub fn chevron(x: *const Ctx, cx: f32, cy: f32, dir: Dir, col: Color) !void {
        const pts: [3]g.Point = switch (dir) {
            .down => .{ .{ .x = cx - 4, .y = cy - 2 }, .{ .x = cx, .y = cy + 2 }, .{ .x = cx + 4, .y = cy - 2 } },
            .up => .{ .{ .x = cx - 4, .y = cy + 2 }, .{ .x = cx, .y = cy - 2 }, .{ .x = cx + 4, .y = cy + 2 } },
            .right => .{ .{ .x = cx - 2, .y = cy - 4 }, .{ .x = cx + 2, .y = cy }, .{ .x = cx - 2, .y = cy + 4 } },
            .left => .{ .{ .x = cx + 2, .y = cy - 4 }, .{ .x = cx - 2, .y = cy }, .{ .x = cx + 2, .y = cy + 4 } },
        };
        try x.d.push(.{ .polyline = .{ .pts = try x.d.dupePoints(&pts), .color = col, .w = 1.5 } });
    }
    pub fn check(x: *const Ctx, cx: f32, cy: f32, col: Color) !void {
        const pts = [_]g.Point{ .{ .x = cx - 3.5, .y = cy }, .{ .x = cx - 1, .y = cy + 2.5 }, .{ .x = cx + 3.5, .y = cy - 2.5 } };
        try x.d.push(.{ .polyline = .{ .pts = try x.d.dupePoints(&pts), .color = col, .w = 1.8 } });
    }
    pub fn statusDot(x: *const Ctx, px: f32, py: f32, tn: style.Tone) !void {
        try x.dot(px, py, 4, x.toneColor(tn));
    }
};
