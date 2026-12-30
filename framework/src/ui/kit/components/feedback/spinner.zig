//! Spinner — rotating arc (and dots variant) driven by time; sizes follow icon tokens.
const std = @import("std");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Variant = enum { arc, dots };
pub const Size = enum { sm, default, lg };

pub fn diameter(t: *const Tokens, s: Size) f32 {
    return switch (s) {
        .sm => t.metrics.icon_sm,
        .default => t.metrics.icon,
        .lg => t.metrics.icon * 1.5,
    };
}
/// Arc start angle (rad) for an 800 ms revolution; sweep 270°.
pub fn arc(now_ms: u64) struct { start: f32, sweep: f32 } {
    const a = @as(f32, @floatFromInt(now_ms % 800)) / 800.0 * 2 * std.math.pi;
    return .{ .start = a, .sweep = 1.5 * std.math.pi };
}
/// Opacity of dot `i` of 3 (staggered bounce).
pub fn dotAlpha(i: usize, now_ms: u64) f32 {
    const ph = @as(f32, @floatFromInt((now_ms + i * 160) % 960)) / 960.0;
    return 0.3 + 0.7 * (0.5 + 0.5 * @sin(ph * 2 * std.math.pi));
}
/// Spinners should request a repaint ~60 Hz only while visible.
pub const frame_interval_ms: u32 = 16;

test "spinner" {
    try std.testing.expectApproxEqAbs(@as(f32, std.math.pi), arc(400).start, 1e-5);
    const a = dotAlpha(0, 0);
    try std.testing.expect(a >= 0.3 and a <= 1.0);
    const t = Tokens.resolve(.{});
    try std.testing.expect(diameter(&t, .lg) > diameter(&t, .sm));
}
