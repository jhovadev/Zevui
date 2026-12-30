//! Sidebar — app shell navigation: expanded / icon-collapsed / offcanvas, keyboard toggle
//! (Ctrl+B), groups with collapsible sections, active item and responsive breakpoint.
const std = @import("std");
const Tween = @import("../../core/motion.zig").Tween;

pub const Collapse = enum { offcanvas, icon, none };
pub const Side = enum { left, right };

pub const Options = struct { collapse: Collapse = .icon, side: Side = .left, width: f32 = 256, icon_width: f32 = 48, mobile_breakpoint: f32 = 768 };

pub const State = struct {
    expanded: bool = true,
    mobile_open: bool = false,
    active: ?u32 = null,
    groups_collapsed: u64 = 0,
    anim: Tween = .{ .duration_us = 200_000 },

    pub fn init() State {
        var s = State{};
        s.anim.snap(1);
        return s;
    }
    pub fn isMobile(o: Options, window_w: f32) bool {
        return window_w < o.mobile_breakpoint;
    }
    pub fn toggle(s: *State, o: Options, window_w: f32) void {
        if (isMobile(o, window_w)) {
            s.mobile_open = !s.mobile_open;
            return;
        }
        if (o.collapse == .none) return;
        s.expanded = !s.expanded;
        s.anim.retarget(if (s.expanded) 1 else 0);
    }
    /// Current rail width (animated). On mobile the sidebar is a Sheet overlay → 0 in layout.
    pub fn width(s: State, o: Options, window_w: f32) f32 {
        if (isMobile(o, window_w)) return 0;
        const collapsed: f32 = if (o.collapse == .icon) o.icon_width else 0;
        return collapsed + (o.width - collapsed) * s.anim.value();
    }
    /// Labels hidden while collapsed to icons (tooltips show them instead).
    pub fn showLabels(s: State) bool {
        return s.anim.value() > 0.6;
    }
    pub fn toggleGroup(s: *State, g: u6) void {
        s.groups_collapsed ^= @as(u64, 1) << g;
    }
    pub fn groupOpen(s: State, g: u6) bool {
        return (s.groups_collapsed >> g) & 1 == 0;
    }
};

test "icon collapse and mobile sheet" {
    const o = Options{};
    var s = State.init();
    try std.testing.expectEqual(@as(f32, 256), s.width(o, 1200));
    s.toggle(o, 1200);
    s.anim.advance(1_000_000);
    try std.testing.expectEqual(@as(f32, 48), s.width(o, 1200));
    try std.testing.expect(!s.showLabels());
    s.toggle(o, 500);
    try std.testing.expect(s.mobile_open);
    try std.testing.expectEqual(@as(f32, 0), s.width(o, 500));
    s.toggleGroup(3);
    try std.testing.expect(!s.groupOpen(3) and s.groupOpen(2));
}
