//! Progress — determinate (smoothed) or indeterminate bar; ETA estimate; label formatting.
const std = @import("std");
const Tween = @import("../../core/motion.zig").Tween;

pub const State = struct {
    value: ?f32 = 0, // null = indeterminate
    shown: Tween = .{ .duration_us = 250_000 },
    started_ms: ?u64 = null,

    pub fn set(s: *State, v: ?f32, now_ms: u64) void {
        s.value = if (v) |x| std.math.clamp(x, 0, 1) else null;
        if (s.started_ms == null and v != null and v.? > 0) s.started_ms = now_ms;
        if (s.value) |x| s.shown.retarget(x);
    }
    pub fn advance(s: *State, dt_us: u64) void {
        s.shown.advance(dt_us);
    }
    /// Indeterminate sweep position in [0,1) for a 1.5 s loop.
    pub fn sweep(now_ms: u64) f32 {
        return @as(f32, @floatFromInt(now_ms % 1500)) / 1500.0;
    }
    /// Linear ETA in ms from elapsed time and progress.
    pub fn eta(s: State, now_ms: u64) ?u64 {
        const v = s.value orelse return null;
        const st = s.started_ms orelse return null;
        if (v <= 0.01 or v >= 1) return null;
        const el: f32 = @floatFromInt(now_ms - st);
        return @intFromFloat(el / v * (1 - v));
    }
    pub fn label(s: State, buf: []u8) []const u8 {
        const v = s.value orelse return "";
        return std.fmt.bufPrint(buf, "{d}%", .{@as(u32, @intFromFloat(@round(v * 100)))}) catch "";
    }
};

test "progress" {
    var s = State{};
    s.set(0.25, 1000);
    s.set(0.5, 3000);
    try std.testing.expectEqual(@as(?u64, 2000), s.eta(3000));
    var b: [8]u8 = undefined;
    try std.testing.expectEqualStrings("50%", s.label(&b));
    s.set(2, 0);
    try std.testing.expectEqual(@as(?f32, 1), s.value);
    s.set(null, 0);
    try std.testing.expectEqual(@as(?u64, null), s.eta(0));
}
