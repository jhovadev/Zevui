//! Skeleton — loading placeholders with a shimmer phase and text-line width variation.
const std = @import("std");
const Tokens = @import("../../core/tokens.zig").Tokens;
const Color = @import("../../core/color.zig").Color;

pub const Shape = enum { rect, text, circle };

/// Shimmer highlight center in [-0.3, 1.3] over a 1.6 s loop (draw a soft band there).
pub fn shimmer(now_ms: u64) f32 {
    return -0.3 + 1.6 * @as(f32, @floatFromInt(now_ms % 1600)) / 1600.0;
}
/// Pulse color oscillating between muted and a lighter mix.
pub fn pulse(t: *const Tokens, now_ms: u64) Color {
    const ph = @as(f32, @floatFromInt(now_ms % 2000)) / 2000.0;
    const k = 0.5 - 0.5 * @cos(ph * 2 * std.math.pi);
    return t.colors.muted.mix(t.colors.muted.mix(t.colors.foreground, 0.08), k);
}
/// Deterministic per-line widths so paragraphs look natural (last line shorter).
pub fn lineWidth(i: usize, lines: usize, full: f32) f32 {
    if (i + 1 == lines) return full * 0.6;
    const k = [_]f32{ 1.0, 0.94, 0.97, 0.9 };
    return full * k[i % k.len];
}
/// Skeletons respect reduced motion by not animating.
pub fn animate(reduced_motion: bool) bool {
    return !reduced_motion;
}

test "skeleton" {
    try std.testing.expectApproxEqAbs(@as(f32, -0.3), shimmer(0), 1e-6);
    try std.testing.expectApproxEqAbs(@as(f32, 60), lineWidth(2, 3, 100), 1e-4);
    const t = Tokens.resolve(.{});
    try std.testing.expect(pulse(&t, 0).eql(t.colors.muted));
}
