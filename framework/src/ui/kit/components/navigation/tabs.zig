//! Tabs — tab list with automatic or manual activation, disabled tabs, orientation and
//! an animated active indicator.
const std = @import("std");
const ListNav = @import("../../primitives/list_nav.zig");
const Tween = @import("../../core/motion.zig").Tween;

pub const Activation = enum { automatic, manual };
pub const Variant = enum { default, line };

pub const State = struct {
    active: usize = 0,
    nav: ListNav.Navigator = .{},
    indicator_x: Tween = .{ .duration_us = 160_000 },
    indicator_w: Tween = .{ .duration_us = 160_000 },

    pub fn select(s: *State, i: usize, disabled: ?[]const bool) bool {
        if (disabled) |d| if (i < d.len and d[i]) return false;
        s.active = i;
        s.nav.highlight = i;
        return true;
    }
    pub const Key = enum { next, prev, first, last, activate };
    pub fn key(s: *State, k: Key, count: usize, disabled: ?[]const bool, mode: Activation) void {
        if (s.nav.highlight == null) s.nav.highlight = s.active;
        const moved = switch (k) {
            .next => s.nav.move(.next, count, disabled),
            .prev => s.nav.move(.prev, count, disabled),
            .first => s.nav.move(.first, count, disabled),
            .last => s.nav.move(.last, count, disabled),
            .activate => s.nav.highlight,
        };
        if (moved) |m| if (mode == .automatic or k == .activate) {
            _ = s.select(m, disabled);
        };
    }
    /// Adapter reports the active trigger's x/width each frame; indicator animates to it.
    pub fn track(s: *State, x: f32, w: f32, dt_us: u64) void {
        s.indicator_x.retarget(x);
        s.indicator_w.retarget(w);
        s.indicator_x.advance(dt_us);
        s.indicator_w.advance(dt_us);
    }
};

test "automatic vs manual activation with disabled skip" {
    var s = State{};
    const dis = [_]bool{ false, true, false };
    s.key(.next, 3, &dis, .automatic);
    try std.testing.expectEqual(@as(usize, 2), s.active);
    var m = State{};
    m.key(.next, 3, &dis, .manual);
    try std.testing.expectEqual(@as(usize, 0), m.active);
    m.key(.activate, 3, &dis, .manual);
    try std.testing.expectEqual(@as(usize, 2), m.active);
    try std.testing.expect(!m.select(1, &dis));
}
