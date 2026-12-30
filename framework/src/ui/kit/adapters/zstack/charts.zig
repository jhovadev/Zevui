//! Native charts: zstack-charts scene/scales/marks + quadtree hit-testing painted onto the
//! kit display list (DVUI paints the same list). No WebView, no JS runtime.
const std = @import("std");
const ch = @import("zstack_charts");
const Color = @import("../../core/color.zig").Color;
const g = @import("../../core/geometry.zig");
const dl = @import("../../render/display_list.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const ChartSpec = ch.ChartSpec;
pub const MarkSpec = ch.MarkSpec;

pub const Tooltip = struct { point_index: usize, x: f32, y: f32, series: []const u8, datum_index: usize, color: Color };

pub const ChartView = struct {
    gpa: std.mem.Allocator,
    scene: ch.ChartScene,
    hit: ch.spatial.hit_test.HitIndex,

    pub fn init(gpa: std.mem.Allocator, spec: ChartSpec) !ChartView {
        var scene = try ch.compile(gpa, spec, ch.monospace);
        errdefer scene.deinit();
        const hit = try ch.spatial.hit_test.HitIndex.build(gpa, scene.points);
        return .{ .gpa = gpa, .scene = scene, .hit = hit };
    }
    pub fn deinit(self: *ChartView) void {
        self.hit.deinit(self.gpa);
        self.scene.deinit();
    }

    /// Nearest data point within `radius` px of a pointer at chart-local (x, y).
    pub fn hover(self: *const ChartView, x: f32, y: f32, radius: f32) ?Tooltip {
        const i = self.hit.pick(x, y, radius) orelse return null;
        const p = self.scene.points[i];
        return .{ .point_index = i, .x = @floatCast(p.x_pixel), .y = @floatCast(p.y_pixel), .series = p.group_label, .datum_index = p.datum_index, .color = parseColor(p.color, Color.hex(0x888888)) };
    }

    /// Paints the scene at `origin`; axis/grid ink follows the theme tokens.
    pub fn paint(self: *const ChartView, list: *dl.DisplayList, origin: g.Point, t: *const Tokens) !void {
        for (self.scene.nodes) |*n| try paintNode(list, n, origin, t);
    }
};

fn parseColor(s: ?[]const u8, fallback: Color) Color {
    const v = s orelse return fallback;
    if (v.len == 7 and v[0] == '#') {
        const x = std.fmt.parseInt(u32, v[1..], 16) catch return fallback;
        return Color.hex(x);
    }
    if (std.mem.eql(u8, v, "currentColor")) return fallback;
    return fallback;
}

fn alpha(c: Color, o: f32) Color {
    return c.withAlpha(@intFromFloat(std.math.clamp(o, 0, 1) * @as(f32, @floatFromInt(c.a))));
}

fn paintNode(list: *dl.DisplayList, n: *const ch.scene.SceneNode, o: g.Point, t: *const Tokens) !void {
    const st = n.style;
    const ink = t.colors.muted_foreground;
    const stroke = alpha(parseColor(st.stroke, ink), st.stroke_opacity * st.opacity);
    const fill = alpha(parseColor(st.fill, t.colors.chart[0]), st.fill_opacity * st.opacity);
    const P = struct {
        fn at(origin: g.Point, x: f64, y: f64) g.Point {
            return .{ .x = origin.x + @as(f32, @floatCast(x)), .y = origin.y + @as(f32, @floatCast(y)) };
        }
    };
    switch (n.payload) {
        .group => |gr| {
            const o2: g.Point = .{ .x = o.x + @as(f32, @floatCast(gr.translate.x)), .y = o.y + @as(f32, @floatCast(gr.translate.y)) };
            if (gr.clip) |c| try list.push(.{ .clip_push = .{ .x = o2.x + @as(f32, @floatCast(c.x)), .y = o2.y + @as(f32, @floatCast(c.y)), .w = @floatCast(c.width), .h = @floatCast(c.height) } });
            for (gr.children) |*c| try paintNode(list, c, o2, t);
            if (gr.clip != null) try list.push(.clip_pop);
        },
        .rule => |r| try list.push(.{ .line = .{ .a = P.at(o, r.x1, r.y1), .b = P.at(o, r.x2, r.y2), .color = stroke, .w = st.stroke_width, .dash = st.dash_array.len > 0 } }),
        .polyline => |pl| {
            const pts = try list.arena.allocator().alloc(g.Point, pl.points.len);
            for (pl.points, pts) |p, *q| q.* = P.at(o, p.x, p.y);
            try list.push(.{ .polyline = .{ .pts = pts, .color = stroke, .w = st.stroke_width } });
        },
        .area => |a| for (a.polygons) |poly| for (poly) |ring| {
            const pts = try list.arena.allocator().alloc(g.Point, ring.len);
            for (ring, pts) |p, *q| q.* = P.at(o, p.x, p.y);
            try list.push(.{ .polyline = .{ .pts = pts, .color = alpha(fill, 1), .w = 0, .fill = fill } });
        },
        .dot => |d| try list.push(.{ .circle = .{ .c = P.at(o, d.x, d.y), .r = @floatCast(d.radius), .fill = fill, .stroke = if (st.stroke != null) stroke else null } }),
        .rect => |r| try list.push(.{ .rect = .{ .r = .{ .x = o.x + @as(f32, @floatCast(r.x)), .y = o.y + @as(f32, @floatCast(r.y)), .w = @floatCast(r.width), .h = @floatCast(r.height) }, .fill = fill, .radius = @floatCast(r.corner_radii.top_left) } }),
        .label => |l| try list.push(.{ .text = .{ .x = o.x + @as(f32, @floatCast(l.x)), .y = o.y + @as(f32, @floatCast(l.y)), .s = try list.dupe(l.text), .size = l.font_size, .color = ink, .anchor = switch (l.anchor) {
            .start => .start,
            .middle => .middle,
            .end => .end,
        } } }),
    }
}

test "bar + line chart compiles, paints and answers quadtree hover" {
    const tk = Tokens.resolve(.{});
    const months = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun" };
    const revenue = [_]f64{ 12, 19, 14, 22, 28, 31 };
    const marks = [_]MarkSpec{
        .{ .id = "revenue", .kind = .bar, .x = .{ .category = &months }, .y = .{ .number = &revenue } },
        .{ .id = "trend", .kind = .line, .x = .{ .category = &months }, .y = .{ .number = &revenue } },
    };
    var view = try ChartView.init(std.testing.allocator, .{ .width = 480, .height = 240, .marks = &marks });
    defer view.deinit();
    var list = dl.DisplayList.init(std.testing.allocator);
    defer list.deinit();
    for (0..2) |_| {
        list.reset();
        try view.paint(&list, .{ .x = 10, .y = 10 }, &tk);
    }
    var rects: usize = 0;
    var lines: usize = 0;
    for (list.cmds.items) |c| switch (c) {
        .rect => rects += 1,
        .polyline => lines += 1,
        else => {},
    };
    try std.testing.expect(rects >= 6);
    try std.testing.expect(lines >= 1);
    const p = view.scene.points[3];
    const tip = view.hover(@floatCast(p.x_pixel + 2), @floatCast(p.y_pixel - 1), 12).?;
    try std.testing.expectEqual(@as(usize, 3), tip.datum_index);
    try std.testing.expect(view.hover(-500, -500, 4) == null);
}
