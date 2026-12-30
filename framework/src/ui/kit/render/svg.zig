//! SVG backend for the display list (headless showcase, docs images, visual tests).
const std = @import("std");
const Allocator = std.mem.Allocator;
const dl = @import("display_list.zig");
const Color = @import("../core/color.zig").Color;

fn col(c: Color, buf: []u8) []const u8 {
    if (c.a == 0) return "none";
    return std.fmt.bufPrint(buf, "rgba({d},{d},{d},{d:.3})", .{ c.r, c.g, c.b, @as(f32, @floatFromInt(c.a)) / 255.0 }) catch "none";
}

fn esc(out: *std.ArrayList(u8), gpa: Allocator, s: []const u8) !void {
    for (s) |ch| switch (ch) {
        '<' => try out.appendSlice(gpa, "&lt;"),
        '>' => try out.appendSlice(gpa, "&gt;"),
        '&' => try out.appendSlice(gpa, "&amp;"),
        '"' => try out.appendSlice(gpa, "&quot;"),
        else => try out.append(gpa, ch),
    };
}

pub fn render(gpa: Allocator, list: *const dl.DisplayList, w: f32, h: f32, bg: Color, out: *std.ArrayList(u8)) !void {
    var b1: [48]u8 = undefined;
    var b2: [48]u8 = undefined;
    try out.print(gpa, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{d}\" height=\"{d}\" viewBox=\"0 0 {d} {d}\">\n", .{ w, h, w, h });
    try out.print(gpa, "<rect width=\"100%\" height=\"100%\" fill=\"{s}\"/>\n", .{col(bg, &b1)});
    var clip_id: u32 = 0;
    for (list.cmds.items) |c| switch (c) {
        .rect => |r| try out.print(gpa, "<rect x=\"{d:.1}\" y=\"{d:.1}\" width=\"{d:.1}\" height=\"{d:.1}\" rx=\"{d:.1}\" fill=\"{s}\" stroke=\"{s}\" stroke-width=\"{d:.1}\"/>\n", .{ r.r.x, r.r.y, @max(0, r.r.w), @max(0, r.r.h), r.radius, col(r.fill, &b1), if (r.stroke) |s| col(s, &b2) else "none", r.stroke_w }),
        .text => |t| {
            const anchor = switch (t.anchor) {
                .start => "start",
                .middle => "middle",
                .end => "end",
            };
            try out.print(gpa, "<text x=\"{d:.1}\" y=\"{d:.1}\" font-size=\"{d:.1}\" font-weight=\"{d}\" fill=\"{s}\" xml:space=\"preserve\" text-anchor=\"{s}\" font-family=\"{s}\"{s}", .{ t.x, t.y, t.size, t.weight, col(t.color, &b1), anchor, if (t.mono) "DejaVu Sans Mono, Consolas, monospace" else "DejaVu Sans, Segoe UI, sans-serif", if (t.underline) " text-decoration=\"underline\"" else "" });
            // Monospace runs are pinned to the layout width so multi-span lines (ANSI, syntax
            // tokens) align regardless of the rasterizer's font hinting.
            if (t.mono and t.s.len > 0) try out.print(gpa, " textLength=\"{d:.1}\" lengthAdjust=\"spacingAndGlyphs\"", .{dl.approxTextWidth(t.s, t.size, true)});
            try out.appendSlice(gpa, ">");
            try esc(out, gpa, t.s);
            try out.appendSlice(gpa, "</text>\n");
        },
        .line => |l| try out.print(gpa, "<line x1=\"{d:.1}\" y1=\"{d:.1}\" x2=\"{d:.1}\" y2=\"{d:.1}\" stroke=\"{s}\" stroke-width=\"{d:.1}\"{s}/>\n", .{ l.a.x, l.a.y, l.b.x, l.b.y, col(l.color, &b1), l.w, if (l.dash) " stroke-dasharray=\"4 3\"" else "" }),
        .circle => |ci| try out.print(gpa, "<circle cx=\"{d:.1}\" cy=\"{d:.1}\" r=\"{d:.1}\" fill=\"{s}\" stroke=\"{s}\" stroke-width=\"{d:.1}\"/>\n", .{ ci.c.x, ci.c.y, ci.r, if (ci.fill) |f| col(f, &b1) else "none", if (ci.stroke) |s| col(s, &b2) else "none", ci.w }),
        .arc => |a| {
            const x0 = a.c.x + a.r * @cos(a.start);
            const y0 = a.c.y + a.r * @sin(a.start);
            const x1 = a.c.x + a.r * @cos(a.end);
            const y1 = a.c.y + a.r * @sin(a.end);
            const large: u8 = if (a.end - a.start > std.math.pi) 1 else 0;
            if (a.fill) {
                try out.print(gpa, "<path d=\"M{d:.2} {d:.2} L{d:.2} {d:.2} A{d:.2} {d:.2} 0 {d} 1 {d:.2} {d:.2} Z\" fill=\"{s}\"/>\n", .{ a.c.x, a.c.y, x0, y0, a.r, a.r, large, x1, y1, col(a.color, &b1) });
            } else {
                try out.print(gpa, "<path d=\"M{d:.2} {d:.2} A{d:.2} {d:.2} 0 {d} 1 {d:.2} {d:.2}\" fill=\"none\" stroke=\"{s}\" stroke-width=\"{d:.1}\" stroke-linecap=\"round\"/>\n", .{ x0, y0, a.r, a.r, large, x1, y1, col(a.color, &b1), a.w });
            }
        },
        .polyline => |p| {
            try out.appendSlice(gpa, "<polyline points=\"");
            for (p.pts) |pt| try out.print(gpa, "{d:.1},{d:.1} ", .{ pt.x, pt.y });
            try out.print(gpa, "\" fill=\"{s}\" stroke=\"{s}\" stroke-width=\"{d:.1}\" stroke-linejoin=\"round\"/>\n", .{ if (p.fill) |f| col(f, &b1) else "none", col(p.color, &b2), p.w });
        },
        .clip_push => |r| {
            clip_id += 1;
            try out.print(gpa, "<clipPath id=\"c{d}\"><rect x=\"{d:.1}\" y=\"{d:.1}\" width=\"{d:.1}\" height=\"{d:.1}\"/></clipPath><g clip-path=\"url(#c{d})\">\n", .{ clip_id, r.x, r.y, r.w, r.h, clip_id });
        },
        .clip_pop => try out.appendSlice(gpa, "</g>\n"),
    };
    try out.appendSlice(gpa, "</svg>\n");
}

test "svg escapes text" {
    const gpa = std.testing.allocator;
    var d = dl.DisplayList.init(gpa);
    defer d.deinit();
    try d.push(.{ .text = .{ .x = 0, .y = 0, .s = "a<b&c", .size = 12, .color = Color.hex(0xffffff) } });
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(gpa);
    try render(gpa, &d, 10, 10, Color.hex(0), &out);
    try std.testing.expect(std.mem.indexOf(u8, out.items, "a&lt;b&amp;c") != null);
}
