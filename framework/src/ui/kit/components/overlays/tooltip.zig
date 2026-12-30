//! Tooltip — short label on hover (delay) or focus (instant), skip-delay between siblings,
//! dismiss on Escape/pointer-down; placement via the shared engine.
const std = @import("std");
const HoverIntent = @import("../../primitives/hover_intent.zig").HoverIntent;
const placement = @import("../../primitives/placement.zig");
const g = @import("../../core/geometry.zig");

/// One provider per window shares skip-delay across all tooltips.
pub const Provider = struct {
    intent: HoverIntent = .{ .open_delay_ms = 500, .close_delay_ms = 0, .skip_window_ms = 300 },
    owner: ?u32 = null,

    /// Call each frame with the id of the trigger under pointer/focus.
    pub fn update(p: *Provider, hot_id: ?u32, focused_id: ?u32, now: u64) ?u32 {
        const id = focused_id orelse hot_id;
        if (id != null and p.owner != null and id.? != p.owner.? and p.intent.open) {
            p.owner = id; // moving between triggers while open: switch instantly
            return id;
        }
        if (id) |x| p.owner = x;
        const open = p.intent.update(hot_id != null, focused_id != null, now);
        if (!open) {
            if (id == null) p.owner = null;
            return null;
        }
        return p.owner;
    }
    pub fn dismiss(p: *Provider) void {
        p.intent.dismiss();
    }
};

pub fn rect(anchor: g.Rect, size: g.Size, viewport: g.Rect, side: g.Side) g.Rect {
    return placement.compute(anchor, size, viewport, .{ .side = side, .@"align" = .center, .offset = 6 }).rect;
}

test "tooltip delay and sibling switching" {
    var p = Provider{};
    try std.testing.expectEqual(@as(?u32, null), p.update(1, null, 0));
    try std.testing.expectEqual(@as(?u32, 1), p.update(1, null, 500));
    try std.testing.expectEqual(@as(?u32, 2), p.update(2, null, 520));
    _ = p.update(null, null, 600);
    try std.testing.expectEqual(@as(?u32, 3), p.update(3, null, 700)); // within skip window
    p.dismiss();
    try std.testing.expectEqual(@as(?u32, 4), p.update(null, 4, 5000)); // focus is instant
}
