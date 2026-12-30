//! Scroll model: clamping, stick-to-bottom (chat/terminal), virtualized row windows and
//! scrollbar thumb geometry. Used by Scroll Area, Message Scroller, Table, Terminal.
const std = @import("std");

pub const Scroll = struct {
    offset: f32 = 0,
    content: f32 = 0,
    viewport: f32 = 0,
    /// When true and the user is at the bottom, growth keeps the view pinned.
    stick_to_bottom: bool = false,
    pinned: bool = true,
    /// Content appended while the user is scrolled up (for "N new messages" pills).
    unseen: u32 = 0,
    bottom_epsilon: f32 = 4,

    pub fn maxOffset(s: Scroll) f32 {
        return @max(0, s.content - s.viewport);
    }
    pub fn atBottom(s: Scroll) bool {
        return s.maxOffset() - s.offset <= s.bottom_epsilon;
    }
    pub fn scrollTo(s: *Scroll, y: f32) void {
        s.offset = std.math.clamp(y, 0, s.maxOffset());
        s.pinned = s.atBottom();
        if (s.pinned) s.unseen = 0;
    }
    pub fn scrollBy(s: *Scroll, dy: f32) void {
        s.scrollTo(s.offset + dy);
    }
    pub fn scrollToBottom(s: *Scroll) void {
        s.scrollTo(s.maxOffset());
    }
    /// Call when content/viewport size changes (e.g. new message appended).
    pub fn resize(s: *Scroll, content: f32, viewport: f32) void {
        const grew = content > s.content;
        s.content = @max(0, content);
        s.viewport = @max(0, viewport);
        if (s.stick_to_bottom and s.pinned) {
            s.offset = s.maxOffset();
        } else {
            if (grew and s.stick_to_bottom) s.unseen += 1;
            s.offset = std.math.clamp(s.offset, 0, s.maxOffset());
        }
    }
    pub const Thumb = struct { pos: f32, len: f32 };
    pub fn thumb(s: Scroll, track: f32, min_len: f32) ?Thumb {
        if (s.content <= s.viewport or track <= 0) return null;
        const len = @max(min_len, track * s.viewport / s.content);
        const pos = (track - len) * (s.offset / s.maxOffset());
        return .{ .pos = pos, .len = len };
    }
    /// Fixed-height virtualization: visible row range [first, end) plus overscan.
    pub fn rowWindow(s: Scroll, row_h: f32, rows: usize, overscan: usize) [2]usize {
        if (row_h <= 0 or rows == 0) return .{ 0, 0 };
        const first: usize = @intFromFloat(@floor(s.offset / row_h));
        const count: usize = @as(usize, @intFromFloat(@ceil(s.viewport / row_h))) + 1;
        const a = first -| overscan;
        return .{ @min(a, rows), @min(rows, first + count + overscan) };
    }
};

test "stick to bottom and unseen counter" {
    var s = Scroll{ .stick_to_bottom = true };
    s.resize(100, 50);
    try std.testing.expectEqual(@as(f32, 50), s.offset);
    s.resize(200, 50);
    try std.testing.expectEqual(@as(f32, 150), s.offset);
    s.scrollBy(-100);
    s.resize(300, 50);
    try std.testing.expectEqual(@as(f32, 50), s.offset);
    try std.testing.expectEqual(@as(u32, 1), s.unseen);
    s.scrollToBottom();
    try std.testing.expectEqual(@as(u32, 0), s.unseen);
}

test "row window and thumb" {
    const s = Scroll{ .offset = 280, .content = 28 * 10_000, .viewport = 300 };
    const w = s.rowWindow(28, 10_000, 2);
    try std.testing.expectEqual([2]usize{ 8, 24 }, w);
    const th = s.thumb(300, 20).?;
    try std.testing.expectEqual(@as(f32, 20), th.len);
}
