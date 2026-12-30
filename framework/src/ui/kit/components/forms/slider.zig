//! Slider — single or range (two thumbs) with step snapping, min distance, keyboard
//! (arrows, PageUp/Down, Home/End), pointer-to-value mapping and nearest-thumb picking.
const std = @import("std");

pub const Options = struct { min: f32 = 0, max: f32 = 100, step: f32 = 1, min_distance: f32 = 0, page_steps: f32 = 10, disabled: bool = false };

pub fn snap(o: Options, v: f32) f32 {
    const c = std.math.clamp(v, o.min, o.max);
    if (o.step <= 0) return c;
    const s = @round((c - o.min) / o.step) * o.step + o.min;
    return std.math.clamp(s, o.min, o.max);
}

pub fn State(comptime thumbs: usize) type {
    comptime std.debug.assert(thumbs == 1 or thumbs == 2);
    return struct {
        const Self = @This();
        values: [thumbs]f32,
        active: ?usize = null,

        pub fn fraction(s: Self, o: Options, i: usize) f32 {
            return (s.values[i] - o.min) / (o.max - o.min);
        }
        pub fn set(s: *Self, o: Options, i: usize, v: f32) void {
            var x = snap(o, v);
            if (thumbs == 2) {
                if (i == 0) x = @min(x, s.values[1] - o.min_distance) else x = @max(x, s.values[0] + o.min_distance);
            }
            s.values[i] = x;
        }
        /// Pointer down at track fraction `f`: picks nearest thumb then moves it.
        pub fn pointer(s: *Self, o: Options, f: f32) void {
            if (o.disabled) return;
            const v = o.min + std.math.clamp(f, 0, 1) * (o.max - o.min);
            const i = s.active orelse blk: {
                if (thumbs == 1) break :blk 0;
                const d0 = @abs(v - s.values[0]);
                const d1 = @abs(v - s.values[1]);
                break :blk if (d1 < d0 or (d1 == d0 and v > s.values[1])) @as(usize, 1) else 0;
            };
            s.active = i;
            s.set(o, i, v);
        }
        pub fn release(s: *Self) void {
            s.active = null;
        }
        pub fn key(s: *Self, o: Options, i: usize, k: enum { inc, dec, page_inc, page_dec, home, end }) void {
            if (o.disabled) return;
            const v = s.values[i];
            s.set(o, i, switch (k) {
                .inc => v + o.step,
                .dec => v - o.step,
                .page_inc => v + o.step * o.page_steps,
                .page_dec => v - o.step * o.page_steps,
                .home => o.min,
                .end => o.max,
            });
        }
    };
}

test "range slider" {
    const o = Options{ .step = 5, .min_distance = 10 };
    var s = State(2){ .values = .{ 20, 80 } };
    s.pointer(o, 0.73); // nearest is thumb 1
    try std.testing.expectEqual(@as(f32, 75), s.values[1]);
    s.release();
    s.pointer(o, 0.9); // thumb 1 is nearest again
    s.release();
    s.set(o, 0, 95);
    try std.testing.expectEqual(@as(f32, 80), s.values[0]); // min distance
    s.key(o, 0, .home);
    try std.testing.expectEqual(@as(f32, 0), s.values[0]);
    var one = State(1){ .values = .{50} };
    one.key(o, 0, .page_inc);
    try std.testing.expectEqual(@as(f32, 100), one.values[0]);
}
