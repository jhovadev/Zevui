//! Input Group — input with leading/trailing addons (icon, text, button, kbd) sharing one border.
const std = @import("std");
const g = @import("../../core/geometry.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const AddonKind = enum { icon, text, button, kbd, spinner };
pub const Addon = struct { kind: AddonKind, width: f32 };

pub const Layout = struct { leading: [4]g.Rect, trailing: [4]g.Rect, input: g.Rect };

/// Packs addons inside the group rect; the input takes the remaining width.
pub fn layout(t: *const Tokens, r: g.Rect, leading: []const Addon, trailing: []const Addon) Layout {
    std.debug.assert(leading.len <= 4 and trailing.len <= 4);
    var l = Layout{ .leading = undefined, .trailing = undefined, .input = undefined };
    const pad = t.metrics.pad_x * 0.75;
    const gap = t.metrics.gap;
    var x = r.x + pad;
    for (leading, 0..) |a, i| {
        l.leading[i] = .{ .x = x, .y = r.y, .w = a.width, .h = r.h };
        x += a.width + gap;
    }
    var xr = r.right() - pad;
    for (trailing, 0..) |a, i| {
        xr -= a.width;
        l.trailing[i] = .{ .x = xr, .y = r.y, .w = a.width, .h = r.h };
        xr -= gap;
    }
    const start = if (leading.len == 0) r.x + t.metrics.pad_x else x;
    const end = if (trailing.len == 0) r.right() - t.metrics.pad_x else xr;
    l.input = .{ .x = start, .y = r.y, .w = @max(0, end - start), .h = r.h };
    return l;
}

test "input takes remaining space" {
    const t = Tokens.resolve(.{});
    const l = layout(&t, .{ .w = 300, .h = 28 }, &.{.{ .kind = .icon, .width = 16 }}, &.{ .{ .kind = .kbd, .width = 40 }, .{ .kind = .button, .width = 24 } });
    try std.testing.expect(l.leading[0].right() < l.input.x);
    try std.testing.expect(l.input.right() < l.trailing[1].x);
    try std.testing.expect(l.trailing[1].right() < l.trailing[0].x);
}
