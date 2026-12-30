//! Frame-rate independent tweening. Caller stores `Tween` and feeds elapsed microseconds
//! (e.g. `dvui.frameTimeNS()` delta). No allocation, no global clock.
const std = @import("std");

pub const Easing = enum { linear, ease_out, ease_in_out, spring };

pub fn ease(e: Easing, t_in: f32) f32 {
    const t = std.math.clamp(t_in, 0, 1);
    return switch (e) {
        .linear => t,
        .ease_out => 1 - (1 - t) * (1 - t) * (1 - t),
        .ease_in_out => if (t < 0.5) 4 * t * t * t else 1 - std.math.pow(f32, -2 * t + 2, 3) / 2,
        .spring => 1 - @exp(-6 * t) * @cos(10 * t),
    };
}

pub const Tween = struct {
    from: f32 = 0,
    to: f32 = 0,
    elapsed_us: u64 = 0,
    duration_us: u64 = 180_000,
    easing: Easing = .ease_out,

    pub fn retarget(self: *Tween, target: f32) void {
        if (self.to == target) return;
        self.from = self.value();
        self.to = target;
        self.elapsed_us = 0;
    }
    pub fn snap(self: *Tween, v: f32) void {
        self.from = v;
        self.to = v;
        self.elapsed_us = self.duration_us;
    }
    pub fn advance(self: *Tween, dt_us: u64) void {
        self.elapsed_us = @min(self.duration_us, self.elapsed_us +| dt_us);
    }
    pub fn progress(self: Tween) f32 {
        if (self.duration_us == 0) return 1;
        return @as(f32, @floatFromInt(self.elapsed_us)) / @as(f32, @floatFromInt(self.duration_us));
    }
    pub fn value(self: Tween) f32 {
        return self.from + (self.to - self.from) * ease(self.easing, self.progress());
    }
    /// True while the adapter should request another frame.
    pub fn animating(self: Tween) bool {
        return self.elapsed_us < self.duration_us and self.from != self.to;
    }
};

test "tween reaches target and retargets from current value" {
    var tw = Tween{ .duration_us = 100 };
    tw.retarget(1);
    tw.advance(50);
    const mid = tw.value();
    try std.testing.expect(mid > 0 and mid < 1);
    tw.retarget(0);
    try std.testing.expectApproxEqAbs(mid, tw.value(), 1e-6);
    tw.advance(1000);
    try std.testing.expectEqual(@as(f32, 0), tw.value());
    try std.testing.expect(!tw.animating());
}
