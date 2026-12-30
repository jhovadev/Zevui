//! Delayed open/close for pointer-hover surfaces (Tooltip, Hover Card, Navigation Menu).
//! Keyboard focus opens immediately. Driven by adapter-supplied monotonic ms.
const std = @import("std");

pub const HoverIntent = struct {
    open_delay_ms: u32 = 500,
    close_delay_ms: u32 = 100,
    open: bool = false,
    pending_since: ?u64 = null,
    /// Skip-delay window: after closing, re-opening a sibling within this window is instant.
    skip_until: u64 = 0,
    skip_window_ms: u32 = 300,

    /// `hot` = pointer over trigger or content, or keyboard focus on trigger.
    pub fn update(h: *HoverIntent, hot: bool, focused: bool, now: u64) bool {
        if (focused and !h.open) {
            h.open = true;
            h.pending_since = null;
            return true;
        }
        const want = hot or focused;
        if (want == h.open) {
            h.pending_since = null;
            return h.open;
        }
        const since = h.pending_since orelse blk: {
            h.pending_since = now;
            break :blk now;
        };
        const delay: u64 = if (want) (if (now < h.skip_until) 0 else h.open_delay_ms) else h.close_delay_ms;
        if (now - since >= delay) {
            h.open = want;
            h.pending_since = null;
            if (!want) h.skip_until = now + h.skip_window_ms;
        }
        return h.open;
    }
    /// Escape or pointer-down dismisses immediately.
    pub fn dismiss(h: *HoverIntent) void {
        h.open = false;
        h.pending_since = null;
    }
    /// Milliseconds until the adapter should repaint to resolve a pending transition.
    pub fn wakeIn(h: HoverIntent, now: u64) ?u64 {
        const since = h.pending_since orelse return null;
        const delay: u64 = if (!h.open) h.open_delay_ms else h.close_delay_ms;
        return (since + delay) -| now;
    }
};

test "hover delay, focus instant, skip window" {
    var h = HoverIntent{};
    try std.testing.expect(!h.update(true, false, 0));
    try std.testing.expectEqual(@as(?u64, 200), h.wakeIn(300));
    try std.testing.expect(h.update(true, false, 500));
    try std.testing.expect(h.update(false, false, 550));
    try std.testing.expect(!h.update(false, false, 650));
    try std.testing.expect(h.update(true, false, 700)); // within skip window
    h.dismiss();
    try std.testing.expect(h.update(false, true, 2000));
}
