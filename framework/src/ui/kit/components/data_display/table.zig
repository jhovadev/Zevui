//! Table — column sizing (fixed/auto/flex with min/max), alignment, striping and virtual rows.
const std = @import("std");
const Scroll = @import("../../primitives/scroll.zig").Scroll;

pub const Align = enum { left, center, right };
pub const Width = union(enum) { fixed: f32, flex: f32 };
pub const Column = struct { header: []const u8, width: Width = .{ .flex = 1 }, min: f32 = 48, max: f32 = std.math.inf(f32), @"align": Align = .left };

/// Distributes `avail` across columns; flex columns share leftovers by weight, honoring min/max
/// (iterative clamp-and-redistribute). Writes widths to `out`.
pub fn layoutColumns(cols: []const Column, avail: f32, out: []f32) void {
    std.debug.assert(out.len >= cols.len);
    var remaining = avail;
    var frozen: u64 = 0;
    for (cols, 0..) |c, i| switch (c.width) {
        .fixed => |w| {
            out[i] = w;
            remaining -= w;
            frozen |= @as(u64, 1) << @intCast(i);
        },
        .flex => {},
    };
    var pass: usize = 0;
    while (pass < cols.len + 1) : (pass += 1) {
        var weight: f32 = 0;
        for (cols, 0..) |c, i| if ((frozen >> @intCast(i)) & 1 == 0) {
            weight += c.width.flex;
        };
        if (weight == 0) break;
        var changed = false;
        for (cols, 0..) |c, i| if ((frozen >> @intCast(i)) & 1 == 0) {
            const w = @max(0, remaining) * c.width.flex / weight;
            if (w < c.min or w > c.max) {
                out[i] = std.math.clamp(w, c.min, c.max);
                remaining -= out[i];
                frozen |= @as(u64, 1) << @intCast(i);
                changed = true;
                break;
            }
            out[i] = w;
        };
        if (!changed) break;
    }
}

pub const State = struct {
    scroll: Scroll = .{},
    hovered_row: ?usize = null,
    pub fn visibleRows(s: State, row_h: f32, rows: usize) [2]usize {
        return s.scroll.rowWindow(row_h, rows, 3);
    }
};

pub fn striped(i: usize) bool {
    return i % 2 == 1;
}

test "column layout honors fixed, min and weights" {
    const cols = [_]Column{
        .{ .header = "ID", .width = .{ .fixed = 60 } },
        .{ .header = "Name", .width = .{ .flex = 2 } },
        .{ .header = "Qty", .width = .{ .flex = 1 }, .min = 120 },
    };
    var w: [3]f32 = undefined;
    layoutColumns(&cols, 360, &w);
    try std.testing.expectEqual(@as(f32, 60), w[0]);
    try std.testing.expectEqual(@as(f32, 180), w[1] + 0);
    try std.testing.expectEqual(@as(f32, 120), w[2]);
    layoutColumns(&cols, 300, &w); // flex would give qty 80 < 120 → clamp, name gets rest
    try std.testing.expectEqual(@as(f32, 120), w[2]);
    try std.testing.expectEqual(@as(f32, 120), w[1]);
}

test "virtual window over 1M rows is O(1)" {
    var s = State{};
    s.scroll.resize(28 * 1_000_000, 560);
    s.scroll.scrollTo(28 * 500_000);
    const w = s.visibleRows(28, 1_000_000);
    try std.testing.expectEqual(@as(usize, 499_997), w[0]);
    try std.testing.expect(w[1] - w[0] < 32);
}
