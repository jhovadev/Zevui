//! Button Group — joins adjacent buttons; outer corners rounded, inner borders shared.
const std = @import("std");
const g = @import("../../core/geometry.zig");

pub const Position = enum { only, first, middle, last };
pub const Corners = struct { tl: bool, tr: bool, br: bool, bl: bool };

pub fn position(i: usize, n: usize) Position {
    if (n <= 1) return .only;
    if (i == 0) return .first;
    if (i + 1 == n) return .last;
    return .middle;
}

/// Which corners keep the radius for item `i` of `n` in the given orientation.
pub fn corners(i: usize, n: usize, o: g.Orientation) Corners {
    const p = position(i, n);
    const start = p == .only or p == .first;
    const end = p == .only or p == .last;
    return switch (o) {
        .horizontal => .{ .tl = start, .bl = start, .tr = end, .br = end },
        .vertical => .{ .tl = start, .tr = start, .bl = end, .br = end },
    };
}

/// Items overlap by the border width so shared borders render once.
pub fn itemOffset(i: usize, border_w: f32, widths: []const f32) f32 {
    var x: f32 = 0;
    for (widths[0..i]) |w| x += w - border_w;
    return x;
}

test "corners and overlap" {
    const c = corners(1, 3, .horizontal);
    try std.testing.expect(!c.tl and !c.tr);
    try std.testing.expect(corners(2, 3, .vertical).bl);
    try std.testing.expectEqual(@as(f32, 99 + 59), itemOffset(2, 1, &.{ 100, 60, 80 }));
}
