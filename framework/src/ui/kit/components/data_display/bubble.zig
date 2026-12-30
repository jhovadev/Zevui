//! Bubble — chat bubble: alignment by side, grouping of consecutive messages, corner shaping.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Side = enum { start, end };
pub const Variant = enum { default, secondary, outline, ghost };
pub const GroupPos = enum { single, first, middle, last };

/// Position of item `i` in a run of consecutive same-sender messages.
pub fn groupPos(senders: []const u32, i: usize) GroupPos {
    const same_prev = i > 0 and senders[i - 1] == senders[i];
    const same_next = i + 1 < senders.len and senders[i + 1] == senders[i];
    if (same_prev and same_next) return .middle;
    if (same_prev) return .last;
    if (same_next) return .first;
    return .single;
}

pub const Radii = struct { tl: f32, tr: f32, br: f32, bl: f32 };
/// Corners facing the sender's edge tighten inside a group (iMessage/Teams-like).
pub fn radii(t: *const Tokens, side: Side, pos: GroupPos) Radii {
    const big = t.radius.xl + 4;
    const small = t.radius.sm;
    const top_tight = pos == .middle or pos == .last;
    const bottom_tight = pos == .middle or pos == .first;
    return switch (side) {
        .start => .{ .tl = if (top_tight) small else big, .bl = if (bottom_tight) small else big, .tr = big, .br = big },
        .end => .{ .tr = if (top_tight) small else big, .br = if (bottom_tight) small else big, .tl = big, .bl = big },
    };
}
pub fn paint(t: *const Tokens, v: Variant, side: Side) style.Paint {
    const c = &t.colors;
    return switch (v) {
        .default => if (side == .end) .{ .fill = c.primary, .text = c.primary_foreground } else .{ .fill = c.muted, .text = c.foreground },
        .secondary => .{ .fill = c.secondary, .text = c.secondary_foreground },
        .outline => .{ .fill = c.background, .text = c.foreground, .border = c.border },
        .ghost => .{ .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .text = c.foreground },
    };
}
/// Max bubble width as a fraction of the container.
pub fn maxWidth(container: f32) f32 {
    return @min(container * 0.8, 680);
}
/// Gap above item: tight inside groups, larger between groups.
pub fn gapAbove(t: *const Tokens, pos: GroupPos) f32 {
    return if (pos == .middle or pos == .last) 2 else t.metrics.gap * 2;
}

test "grouping" {
    const s = [_]u32{ 1, 1, 1, 2, 1 };
    try std.testing.expectEqual(GroupPos.first, groupPos(&s, 0));
    try std.testing.expectEqual(GroupPos.middle, groupPos(&s, 1));
    try std.testing.expectEqual(GroupPos.last, groupPos(&s, 2));
    try std.testing.expectEqual(GroupPos.single, groupPos(&s, 3));
    const t = Tokens.resolve(.{});
    const r = radii(&t, .end, .middle);
    try std.testing.expect(r.tr < r.tl and r.br < r.bl);
}
