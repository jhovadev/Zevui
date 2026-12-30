//! Aspect Ratio — computes a content rect of a fixed ratio inside available space.
const std = @import("std");
const g = @import("../../core/geometry.zig");

pub const Fit = enum { contain, cover, width };

pub fn fit(avail: g.Rect, ratio: f32, mode: Fit) g.Rect {
    std.debug.assert(ratio > 0);
    var w = avail.w;
    var h = avail.w / ratio;
    switch (mode) {
        .width => {},
        .contain => if (h > avail.h) {
            h = avail.h;
            w = h * ratio;
        },
        .cover => if (h < avail.h) {
            h = avail.h;
            w = h * ratio;
        },
    }
    return .{ .x = avail.x + (avail.w - w) / 2, .y = avail.y + (if (mode == .width) 0 else (avail.h - h) / 2), .w = w, .h = h };
}

test "16:9 contain and cover" {
    const r = fit(.{ .w = 400, .h = 100 }, 16.0 / 9.0, .contain);
    try std.testing.expectApproxEqAbs(@as(f32, 177.78), r.w, 0.01);
    try std.testing.expectApproxEqAbs(@as(f32, 111.11), r.x, 0.01);
    const c = fit(.{ .w = 400, .h = 300 }, 16.0 / 9.0, .cover);
    try std.testing.expectEqual(@as(f32, 300), c.h);
    try std.testing.expectEqual(@as(f32, 225), fit(.{ .w = 400, .h = 1 }, 16.0 / 9.0, .width).h);
}
