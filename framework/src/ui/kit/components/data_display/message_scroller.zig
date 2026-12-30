//! Message Scroller — variable-height virtualized message list with stick-to-bottom,
//! "jump to latest" pill and anchored prepend (loading history without a jump).
const std = @import("std");
const Allocator = std.mem.Allocator;
const Scroll = @import("../../primitives/scroll.zig").Scroll;

pub const State = struct {
    scroll: Scroll = .{ .stick_to_bottom = true },
    /// prefix[i] = y of item i; prefix.len = items + 1. Explicit allocator.
    prefix: std.ArrayList(f32) = .empty,
    estimated_h: f32 = 64,

    pub fn deinit(s: *State, gpa: Allocator) void {
        s.prefix.deinit(gpa);
    }
    /// Rebuild offsets from measured heights (0 = unmeasured → estimate).
    pub fn setHeights(s: *State, gpa: Allocator, heights: []const f32, gap: f32) !void {
        try s.prefix.resize(gpa, heights.len + 1);
        var y: f32 = 0;
        for (heights, 0..) |h, i| {
            s.prefix.items[i] = y;
            y += (if (h > 0) h else s.estimated_h) + gap;
        }
        s.prefix.items[heights.len] = y;
        s.scroll.resize(y, s.scroll.viewport);
    }
    pub fn setViewport(s: *State, h: f32) void {
        s.scroll.resize(s.scroll.content, h);
    }
    /// Visible item range [first, end) via binary search over prefix sums: O(log n).
    pub fn window(s: State, overscan: usize) [2]usize {
        const p = s.prefix.items;
        if (p.len < 2) return .{ 0, 0 };
        const n = p.len - 1;
        const top = s.scroll.offset;
        const bot = top + s.scroll.viewport;
        const first = upperBound(p[0..n], top) -| 1;
        var end = upperBound(p[0..n], bot);
        end = @min(n, end + overscan);
        return .{ first -| overscan, end };
    }
    fn upperBound(xs: []const f32, v: f32) usize {
        var lo: usize = 0;
        var hi: usize = xs.len;
        while (lo < hi) {
            const mid = (lo + hi) / 2;
            if (xs[mid] <= v) lo = mid + 1 else hi = mid;
        }
        return lo;
    }
    /// Prepending older history: keep the same item under the viewport by shifting offset.
    pub fn prepend(s: *State, gpa: Allocator, heights: []const f32, gap: f32, added: usize) !void {
        const old_off = s.scroll.offset;
        const was_pinned = s.scroll.pinned;
        try s.setHeights(gpa, heights, gap);
        const shift = if (added < s.prefix.items.len) s.prefix.items[added] else 0;
        if (!was_pinned) s.scroll.scrollTo(old_off + shift);
    }
    pub fn showJumpToLatest(s: State) bool {
        return !s.scroll.pinned;
    }
    pub fn jumpToLatest(s: *State) void {
        s.scroll.scrollToBottom();
    }
};

test "variable heights, window, pinned growth, prepend anchor" {
    const gpa = std.testing.allocator;
    var s = State{};
    defer s.deinit(gpa);
    s.setViewport(200);
    var hs: [100]f32 = undefined;
    for (&hs, 0..) |*h, i| h.* = if (i % 2 == 0) 40 else 100;
    try s.setHeights(gpa, &hs, 0);
    try std.testing.expect(s.scroll.atBottom());
    const w = s.window(0);
    try std.testing.expectEqual(@as(usize, 100), w[1]);
    try std.testing.expect(w[1] - w[0] <= 5);
    s.scroll.scrollTo(0);
    try std.testing.expect(s.showJumpToLatest());
    var more: [110]f32 = undefined;
    for (more[0..10]) |*h| h.* = 50;
    @memcpy(more[10..], &hs);
    try s.prepend(gpa, &more, 0, 10);
    try std.testing.expectEqual(@as(f32, 500), s.scroll.offset);
}
