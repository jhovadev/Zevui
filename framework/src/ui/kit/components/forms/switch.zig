//! Switch — on/off with animated thumb; geometry for track/thumb.
const std = @import("std");
const Tween = @import("../../core/motion.zig").Tween;
const Tokens = @import("../../core/tokens.zig").Tokens;
const g = @import("../../core/geometry.zig");

pub const State = struct {
    on: bool = false,
    anim: Tween = .{ .duration_us = 140_000 },
    pub fn init(on: bool) State {
        var s = State{ .on = on };
        s.anim.snap(if (on) 1 else 0);
        return s;
    }
    pub fn toggle(s: *State, disabled: bool) bool {
        if (disabled) return false;
        s.on = !s.on;
        s.anim.retarget(if (s.on) 1 else 0);
        return true;
    }
};

pub fn thumbRect(t: *const Tokens, track: g.Rect, s: State) g.Rect {
    _ = t;
    const pad: f32 = 2;
    const d = track.h - 2 * pad;
    const travel = track.w - 2 * pad - d;
    return .{ .x = track.x + pad + travel * s.anim.value(), .y = track.y + pad, .w = d, .h = d };
}

test "switch thumb travels" {
    const t = Tokens.resolve(.{});
    var s = State.init(false);
    const tr = g.Rect{ .w = t.metrics.switch_w, .h = t.metrics.switch_h };
    try std.testing.expectEqual(@as(f32, 2), thumbRect(&t, tr, s).x);
    _ = s.toggle(false);
    s.anim.advance(1_000_000);
    try std.testing.expectEqual(tr.w - 2 - (tr.h - 4), thumbRect(&t, tr, s).x);
    try std.testing.expect(!s.toggle(true));
}
