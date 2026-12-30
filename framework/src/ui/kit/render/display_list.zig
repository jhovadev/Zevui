//! Display list — backend-neutral draw commands produced by component painters.
//! The DVUI adapter replays these with DVUI's path/text APIs; the SVG backend replays them
//! for headless screenshots and visual regression. Strings are copied into a per-frame arena
//! (reset each frame → no per-command heap traffic in steady state).
const std = @import("std");
const Allocator = std.mem.Allocator;
const Color = @import("../core/color.zig").Color;
const g = @import("../core/geometry.zig");
const style = @import("../core/style.zig");
const tokens = @import("../core/tokens.zig");

pub const Anchor = enum { start, middle, end };

pub const Cmd = union(enum) {
    rect: struct { r: g.Rect, fill: Color, stroke: ?Color = null, stroke_w: f32 = 1, radius: f32 = 0 },
    text: struct { x: f32, y: f32, s: []const u8, size: f32, color: Color, weight: u16 = 400, mono: bool = false, anchor: Anchor = .start, underline: bool = false },
    line: struct { a: g.Point, b: g.Point, color: Color, w: f32 = 1, dash: bool = false },
    circle: struct { c: g.Point, r: f32, fill: ?Color = null, stroke: ?Color = null, w: f32 = 1 },
    arc: struct { c: g.Point, r: f32, start: f32, end: f32, color: Color, w: f32 = 2, fill: bool = false },
    polyline: struct { pts: []const g.Point, color: Color, w: f32 = 2, fill: ?Color = null },
    clip_push: g.Rect,
    clip_pop,
};

pub const DisplayList = struct {
    gpa: Allocator,
    arena: std.heap.ArenaAllocator,
    cmds: std.ArrayList(Cmd) = .empty,

    pub fn init(gpa: Allocator) DisplayList {
        return .{ .gpa = gpa, .arena = std.heap.ArenaAllocator.init(gpa) };
    }
    pub fn deinit(d: *DisplayList) void {
        d.cmds.deinit(d.gpa);
        d.arena.deinit();
    }
    /// Start a new frame; keeps capacity.
    pub fn reset(d: *DisplayList) void {
        d.cmds.clearRetainingCapacity();
        _ = d.arena.reset(.retain_capacity);
    }
    pub fn push(d: *DisplayList, c: Cmd) !void {
        try d.cmds.append(d.gpa, c);
    }
    pub fn dupe(d: *DisplayList, s: []const u8) ![]const u8 {
        return d.arena.allocator().dupe(u8, s);
    }
    pub fn print(d: *DisplayList, comptime f: []const u8, args: anytype) ![]const u8 {
        return std.fmt.allocPrint(d.arena.allocator(), f, args);
    }
    pub fn dupePoints(d: *DisplayList, p: []const g.Point) ![]const g.Point {
        return d.arena.allocator().dupe(g.Point, p);
    }

    // ---- convenience painters shared by all components ----
    pub fn box(d: *DisplayList, r: g.Rect, p: style.Paint, radius: f32) !void {
        const a = p.opacity;
        try d.push(.{ .rect = .{ .r = r, .fill = fade(p.fill, a), .stroke = if (p.border) |b| fade(b, a) else null, .radius = radius } });
        if (p.ring) |ring| try d.push(.{ .rect = .{ .r = r.inset(-3), .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .stroke = ring.withAlpha(140), .stroke_w = 2, .radius = radius + 3 } });
    }
    pub fn label(d: *DisplayList, x: f32, y: f32, s: []const u8, ts: tokens.TextStyle, c: Color, anchor: Anchor) !void {
        try d.push(.{ .text = .{ .x = x, .y = y, .s = try d.dupe(s), .size = ts.size, .color = c, .weight = @backingInt(ts.weight), .mono = ts.mono, .anchor = anchor } });
    }
    /// Text vertically centered in `r` (baseline approximation 0.35em below center).
    pub fn labelIn(d: *DisplayList, r: g.Rect, s: []const u8, ts: tokens.TextStyle, c: Color, anchor: Anchor) !void {
        const x = switch (anchor) {
            .start => r.x,
            .middle => r.x + r.w / 2,
            .end => r.right(),
        };
        try d.label(x, r.y + r.h / 2 + ts.size * 0.35, s, ts, c, anchor);
    }
};

fn fade(c: Color, a: u8) Color {
    return c.withAlpha(@intCast((@as(u16, c.a) * a) / 255));
}

/// Approximate advance width used by headless backends (adapters use real font metrics).
pub fn approxTextWidth(s: []const u8, size: f32, mono: bool) f32 {
    const n = std.unicode.utf8CountCodepoints(s) catch s.len;
    return @as(f32, @floatFromInt(n)) * size * (if (mono) @as(f32, 0.6) else 0.54);
}

test "display list frame reuse is leak-free" {
    var d = DisplayList.init(std.testing.allocator);
    defer d.deinit();
    const t = tokens.Tokens.resolve(.{});
    for (0..3) |_| {
        d.reset();
        try d.box(.{ .w = 10, .h = 10 }, style.control(&t, .default, .{ .focused = true }), 4);
        try d.labelIn(.{ .w = 100, .h = 20 }, "Hola", t.type.body, t.colors.foreground, .middle);
    }
    try std.testing.expectEqual(@as(usize, 3), d.cmds.items.len);
}
