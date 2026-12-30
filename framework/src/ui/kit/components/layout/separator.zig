//! Separator — 1px divider, horizontal or vertical, decorative or semantic.
const std = @import("std");
const g = @import("../../core/geometry.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;
const Color = @import("../../core/color.zig").Color;

pub const Options = struct { orientation: g.Orientation = .horizontal, decorative: bool = true, inset: f32 = 0 };

pub fn rect(avail: g.Rect, t: *const Tokens, o: Options) g.Rect {
    const w = t.metrics.border_w;
    return switch (o.orientation) {
        .horizontal => .{ .x = avail.x + o.inset, .y = avail.y + (avail.h - w) / 2, .w = avail.w - 2 * o.inset, .h = w },
        .vertical => .{ .x = avail.x + (avail.w - w) / 2, .y = avail.y + o.inset, .w = w, .h = avail.h - 2 * o.inset },
    };
}
pub fn color(t: *const Tokens) Color {
    return t.colors.border;
}

test "separator centered" {
    const t = Tokens.resolve(.{});
    const r = rect(.{ .w = 100, .h = 9 }, &t, .{ .inset = 8 });
    try std.testing.expectEqual(@as(f32, 4), r.y);
    try std.testing.expectEqual(@as(f32, 84), r.w);
}
