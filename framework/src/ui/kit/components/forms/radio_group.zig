//! Radio Group — single choice; arrow keys move AND select (WAI-ARIA), skipping disabled.
const std = @import("std");
const ListNav = @import("../../primitives/list_nav.zig");
const g = @import("../../core/geometry.zig");

pub const State = struct {
    selected: ?usize = null,
    nav: ListNav.Navigator = .{ .wrap = true },
    required: bool = false,

    pub fn select(s: *State, i: usize, disabled: ?[]const bool) bool {
        if (disabled) |d| if (i < d.len and d[i]) return false;
        s.selected = i;
        s.nav.highlight = i;
        return true;
    }
    pub fn key(s: *State, k: enum { next, prev }, count: usize, disabled: ?[]const bool) void {
        if (s.nav.highlight == null) s.nav.highlight = s.selected;
        const m = s.nav.move(if (k == .next) .next else .prev, count, disabled) orelse return;
        _ = s.select(m, disabled);
    }
    /// Tab stop: selected item, else first enabled.
    pub fn tabStop(s: State, count: usize, disabled: ?[]const bool) ?usize {
        if (s.selected) |x| return x;
        for (0..count) |i| if (disabled == null or i >= disabled.?.len or !disabled.?[i]) return i;
        return null;
    }
    pub fn valid(s: State) bool {
        return !s.required or s.selected != null;
    }
};

pub const orientation_default: g.Orientation = .vertical;

test "radio keyboard selects" {
    var s = State{ .required = true };
    try std.testing.expect(!s.valid());
    const dis = [_]bool{ true, false, false };
    try std.testing.expectEqual(@as(?usize, 1), s.tabStop(3, &dis));
    s.key(.next, 3, &dis);
    try std.testing.expectEqual(@as(?usize, 1), s.selected);
    s.key(.prev, 3, &dis); // wraps past disabled 0
    try std.testing.expectEqual(@as(?usize, 2), s.selected);
}
