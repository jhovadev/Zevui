//! TinyVG -> kit display list. Flattens cubic/quadratic segments into polylines scaled
//! to the requested pixel size, so headless/SVG renderers draw the same icons as DVUI.
const std = @import("std");
const lucide = @import("zlucide");
const g = @import("../../core/geometry.zig");
const Color = @import("../../core/color.zig").Color;
const dl = @import("../../render/display_list.zig");

pub const Options = struct {
    origin: g.Point = .{},
    size_px: f32 = 16,
    color: Color,
    /// Stroke width in icon units (Lucide = 2 on a 24 canvas); scaled with size.
    stroke_width: f32 = lucide.stroke_width,
    curve_steps: u8 = 8,
};

const Builder = struct {
    list: *dl.DisplayList,
    o: Options,
    scale: f32,
    pts: std.ArrayList(g.Point) = .empty,
    cur: lucide.tvg.Point = .{ .x = 0, .y = 0 },
    start_pt: lucide.tvg.Point = .{ .x = 0, .y = 0 },
    err: ?anyerror = null,

    fn map(b: *Builder, p: lucide.tvg.Point) g.Point {
        return .{ .x = b.o.origin.x + p.x * b.scale, .y = b.o.origin.y + p.y * b.scale };
    }
    fn add(b: *Builder, p: lucide.tvg.Point) void {
        if (b.err != null) return;
        b.pts.append(b.list.arena.allocator(), b.map(p)) catch |e| {
            b.err = e;
        };
        b.cur = p;
    }
    fn flush(b: *Builder) void {
        if (b.err != null or b.pts.items.len < 2) {
            b.pts.clearRetainingCapacity();
            return;
        }
        const owned = b.list.dupePoints(b.pts.items) catch |e| {
            b.err = e;
            return;
        };
        b.list.push(.{ .polyline = .{ .pts = owned, .color = b.o.color, .w = b.o.stroke_width * b.scale } }) catch |e| {
            b.err = e;
        };
        b.pts.clearRetainingCapacity();
    }
    pub fn segmentStart(b: *Builder, p: lucide.tvg.Point) void {
        b.flush();
        b.start_pt = p;
        b.add(p);
    }
    pub fn element(b: *Builder, e: lucide.tvg.Element, _: ?f32) void {
        const n: f32 = @floatFromInt(@max(b.o.curve_steps, 2));
        switch (e) {
            .line => |p| b.add(p),
            .horizontal => |x| b.add(.{ .x = x, .y = b.cur.y }),
            .vertical => |y| b.add(.{ .x = b.cur.x, .y = y }),
            .close => b.add(b.start_pt),
            .cubic => |c| {
                const p0 = b.cur;
                var i: f32 = 1;
                while (i <= n) : (i += 1) {
                    const t = i / n;
                    const u = 1 - t;
                    b.add(.{
                        .x = u * u * u * p0.x + 3 * u * u * t * c.c0.x + 3 * u * t * t * c.c1.x + t * t * t * c.p1.x,
                        .y = u * u * u * p0.y + 3 * u * u * t * c.c0.y + 3 * u * t * t * c.c1.y + t * t * t * c.p1.y,
                    });
                }
            },
            .quadratic => |q| {
                const p0 = b.cur;
                var i: f32 = 1;
                while (i <= n) : (i += 1) {
                    const t = i / n;
                    const u = 1 - t;
                    b.add(.{ .x = u * u * p0.x + 2 * u * t * q.c.x + t * t * q.p1.x, .y = u * u * p0.y + 2 * u * t * q.c.y + t * t * q.p1.y });
                }
            },
            // ZLucide's generator emits curves as cubics; raw arcs degrade to their chord.
            .arc_circle => |a| b.add(a.p1),
            .arc_ellipse => |a| b.add(a.p1),
        }
    }
    pub fn commandEnd(b: *Builder) void {
        b.flush();
    }
};

/// Appends the icon as polylines; memory is owned by the display list's frame arena.
pub fn draw(list: *dl.DisplayList, bytes: []const u8, o: Options) !void {
    const header = try lucide.tvg.parseHeader(bytes);
    var b: Builder = .{ .list = list, .o = o, .scale = o.size_px / @as(f32, @floatFromInt(header.width)) };
    _ = try lucide.tvg.walk(bytes, &b);
    b.flush();
    if (b.err) |e| return e;
}

test "icons flatten into scaled polylines inside the target box, leak-free across frames" {
    var list = dl.DisplayList.init(std.testing.allocator);
    defer list.deinit();
    for (0..3) |_| {
        list.reset();
        try draw(&list, lucide.icons.chevron_down, .{ .origin = .{ .x = 10, .y = 10 }, .size_px = 16, .color = Color.hex(0xffffff) });
        try draw(&list, lucide.icons.search, .{ .origin = .{ .x = 40, .y = 10 }, .size_px = 32, .color = Color.hex(0xffffff) });
    }
    try std.testing.expect(list.cmds.items.len >= 2);
    for (list.cmds.items) |c| {
        const pl = c.polyline;
        try std.testing.expect(pl.pts.len >= 2);
        for (pl.pts) |p| {
            try std.testing.expect(p.x >= 9 and p.x <= 73);
            try std.testing.expect(p.y >= 9 and p.y <= 43);
        }
    }
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 * 16.0 / 24.0), list.cmds.items[0].polyline.w, 1e-4);
}
