//! Navigation Menu — top-level site/app navigation with hover-intent flyout panels,
//! a shared viewport whose size animates between panels, and an active-link marker.
const std = @import("std");
const HoverIntent = @import("../../primitives/hover_intent.zig").HoverIntent;
const Tween = @import("../../core/motion.zig").Tween;

pub const Item = struct { label: []const u8, has_panel: bool = false, active: bool = false };

pub const State = struct {
    intent: HoverIntent = .{ .open_delay_ms = 200, .close_delay_ms = 300 },
    current: ?usize = null,
    pending: ?usize = null,
    vp_w: Tween = .{ .duration_us = 200_000 },
    vp_h: Tween = .{ .duration_us = 200_000 },

    /// `hot_item`: trigger under pointer (or null); `over_panel`: pointer inside viewport.
    pub fn update(s: *State, items: []const Item, hot_item: ?usize, over_panel: bool, now: u64) void {
        if (hot_item) |h| if (items[h].has_panel) {
            if (s.intent.open and s.current != null) {
                s.current = h; // switching between triggers is instant once open
            } else s.pending = h;
        };
        const hot = (hot_item != null and items[hot_item.?].has_panel) or over_panel;
        const was = s.intent.open;
        const open = s.intent.update(hot, false, now);
        if (open and !was) s.current = s.pending;
        if (!open) s.current = null;
    }
    pub fn clickTrigger(s: *State, i: usize) void {
        if (s.current == i) {
            s.intent.dismiss();
            s.current = null;
        } else {
            s.intent.open = true;
            s.current = i;
        }
    }
    pub fn setPanelSize(s: *State, w: f32, h: f32, dt_us: u64) void {
        s.vp_w.retarget(w);
        s.vp_h.retarget(h);
        s.vp_w.advance(dt_us);
        s.vp_h.advance(dt_us);
    }
};

test "hover intent then instant switching" {
    const items = [_]Item{ .{ .label = "Docs", .has_panel = true }, .{ .label = "Components", .has_panel = true }, .{ .label = "Blog" } };
    var s = State{};
    s.update(&items, 0, false, 0);
    try std.testing.expectEqual(@as(?usize, null), s.current);
    s.update(&items, 0, false, 250);
    try std.testing.expectEqual(@as(?usize, 0), s.current);
    s.update(&items, 1, false, 260);
    try std.testing.expectEqual(@as(?usize, 1), s.current);
    s.update(&items, null, true, 400);
    try std.testing.expectEqual(@as(?usize, 1), s.current);
    s.update(&items, null, false, 500);
    s.update(&items, null, false, 900);
    try std.testing.expectEqual(@as(?usize, null), s.current);
}
