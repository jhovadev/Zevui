//! Carousel — paged slides with loop, slides-per-view, drag/swipe threshold and autoplay.
const std = @import("std");
const Tween = @import("../../core/motion.zig").Tween;

pub const Options = struct { count: usize, per_view: usize = 1, loop: bool = false, autoplay_ms: ?u32 = null, swipe_threshold: f32 = 0.2 };

pub const State = struct {
    index: usize = 0,
    anim: Tween = .{ .duration_us = 280_000 },
    drag_px: f32 = 0,
    last_auto_ms: u64 = 0,
    paused: bool = false,

    pub fn maxIndex(o: Options) usize {
        return o.count -| o.per_view;
    }
    pub fn canPrev(s: State, o: Options) bool {
        return o.loop or s.index > 0;
    }
    pub fn canNext(s: State, o: Options) bool {
        return o.loop or s.index < maxIndex(o);
    }
    pub fn goTo(s: *State, o: Options, i: usize) void {
        s.index = @min(i, maxIndex(o));
        s.anim.retarget(@floatFromInt(s.index));
    }
    pub fn next(s: *State, o: Options) void {
        if (s.index < maxIndex(o)) s.goTo(o, s.index + 1) else if (o.loop) s.goTo(o, 0);
    }
    pub fn prev(s: *State, o: Options) void {
        if (s.index > 0) s.goTo(o, s.index - 1) else if (o.loop) s.goTo(o, maxIndex(o));
    }
    /// End of a drag of `px` pixels across a viewport `width` wide.
    pub fn release(s: *State, o: Options, width: f32) void {
        const frac = s.drag_px / @max(1, width);
        s.drag_px = 0;
        if (frac <= -o.swipe_threshold) s.next(o) else if (frac >= o.swipe_threshold) s.prev(o);
    }
    pub fn tick(s: *State, o: Options, now_ms: u64) void {
        const every = o.autoplay_ms orelse return;
        if (s.paused) {
            s.last_auto_ms = now_ms;
            return;
        }
        if (now_ms - s.last_auto_ms >= every) {
            s.last_auto_ms = now_ms;
            s.next(o);
        }
    }
    /// Track translation in slide units (animated + live drag).
    pub fn trackOffset(s: State, slide_w: f32) f32 {
        return -s.anim.value() * slide_w + s.drag_px;
    }
};

test "loop, per_view, swipe, autoplay" {
    const o = Options{ .count = 5, .per_view = 2, .loop = true, .autoplay_ms = 1000 };
    var s = State{};
    s.prev(o);
    try std.testing.expectEqual(@as(usize, 3), s.index);
    s.next(o);
    try std.testing.expectEqual(@as(usize, 0), s.index);
    s.drag_px = -100;
    s.release(o, 300);
    try std.testing.expectEqual(@as(usize, 1), s.index);
    s.tick(o, 1000);
    try std.testing.expectEqual(@as(usize, 2), s.index);
    const no = Options{ .count = 3 };
    var t = State{};
    try std.testing.expect(!t.canPrev(no));
}
