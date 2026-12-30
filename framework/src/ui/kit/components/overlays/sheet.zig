//! Sheet — side panel (top/right/bottom/left) extending Dialog: slide animation, size.
const std = @import("std");
const modal = @import("../../primitives/modal.zig");
const g = @import("../../core/geometry.zig");

pub const Options = struct { side: g.Side = .right, size: f32 = 384, policy: modal.Policy = .{} };

pub const State = struct {
    m: modal.Modal = .{},
    pub fn open(s: *State) void {
        s.m.show();
    }
    pub fn close(s: *State, why: modal.CloseReason) bool {
        return s.m.requestClose(why);
    }
};

/// Panel rect at animation progress (slides in from its edge).
pub fn rect(window: g.Rect, o: Options, s: State) g.Rect {
    const p = s.m.vis.progress();
    const horizontal = o.side == .left or o.side == .right;
    const sz = @min(o.size, if (horizontal) window.w * 0.9 else window.h * 0.9);
    const hidden = sz * (1 - p);
    return switch (o.side) {
        .right => .{ .x = window.right() - sz + hidden, .y = window.y, .w = sz, .h = window.h },
        .left => .{ .x = window.x - hidden, .y = window.y, .w = sz, .h = window.h },
        .top => .{ .x = window.x, .y = window.y - hidden, .w = window.w, .h = sz },
        .bottom => .{ .x = window.x, .y = window.bottom() - sz + hidden, .w = window.w, .h = sz },
    };
}

test "sheet slides" {
    var s = State{};
    const w = g.Rect{ .w = 1000, .h = 600 };
    try std.testing.expectEqual(@as(f32, 1000), rect(w, .{}, s).x);
    s.open();
    s.m.vis.advance(1_000_000);
    try std.testing.expectEqual(@as(f32, 616), rect(w, .{}, s).x);
    try std.testing.expectEqual(@as(f32, 60), rect(w, .{ .side = .bottom, .size = 9999 }, s).y); // capped at 90% height
}
