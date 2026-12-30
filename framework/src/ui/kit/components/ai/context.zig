//! Context — model context-window usage meter: used/max tokens, breakdown (input, output,
//! reasoning, cached), optional cost estimate, warning thresholds.
const std = @import("std");
const style = @import("../../core/style.zig");
const fmt = @import("../../primitives/format.zig");

pub const Usage = struct { input: u64 = 0, output: u64 = 0, reasoning: u64 = 0, cached: u64 = 0 };
/// Prices per 1M tokens in the app's currency (app supplies them; no defaults are assumed).
pub const Prices = struct { input: f64 = 0, output: f64 = 0, cached: f64 = 0 };

pub fn used(u: Usage) u64 {
    return u.input + u.output + u.reasoning;
}
pub fn fraction(u: Usage, max: u64) f32 {
    if (max == 0) return 0;
    return @floatCast(@min(1.0, @as(f64, @floatFromInt(used(u))) / @as(f64, @floatFromInt(max))));
}
pub fn tone(f: f32) style.Tone {
    return if (f >= 0.9) .destructive else if (f >= 0.7) .warning else .neutral;
}
pub fn cost(u: Usage, p: Prices) f64 {
    const m = 1_000_000.0;
    const uncached = @as(f64, @floatFromInt(u.input -| u.cached));
    return uncached * p.input / m + @as(f64, @floatFromInt(u.cached)) * p.cached / m + @as(f64, @floatFromInt(u.output + u.reasoning)) * p.output / m;
}
/// "45.2K / 200.0K (23%)"
pub fn label(u: Usage, max: u64, buf: []u8) []const u8 {
    var a: [16]u8 = undefined;
    var b: [16]u8 = undefined;
    const pct: u32 = @intFromFloat(@round(fraction(u, max) * 100));
    return std.fmt.bufPrint(buf, "{s} / {s} ({d}%)", .{ fmt.compact(used(u), &a), fmt.compact(max, &b), pct }) catch "";
}

test "context meter" {
    const u = Usage{ .input = 40_000, .output = 5_000, .reasoning = 200, .cached = 30_000 };
    var b: [48]u8 = undefined;
    try std.testing.expectEqualStrings("45.2K / 200.0K (23%)", label(u, 200_000, &b));
    try std.testing.expectEqual(style.Tone.warning, tone(0.75));
    try std.testing.expectApproxEqAbs(@as(f64, 0.0104 + 0.003 + 0.0052), cost(u, .{ .input = 1.04, .output = 1.0, .cached = 0.1 }), 1e-9);
}
