//! Toggle Group — set of toggles with single or multiple selection and roving focus.
const std = @import("std");
const ListNav = @import("../../primitives/list_nav.zig");

pub const Mode = enum { single, multiple };

/// Up to 64 items; bit i = pressed. Fixed size keeps it allocation-free.
pub const State = struct {
    pressed: u64 = 0,
    nav: ListNav.Navigator = .{},
    /// Single mode: allow deselecting the active item (shadcn default true).
    allow_empty: bool = true,

    pub fn isOn(s: State, i: usize) bool {
        return (s.pressed >> @intCast(i)) & 1 == 1;
    }
    pub fn activate(s: *State, mode: Mode, i: usize, n: usize, disabled: ?[]const bool) void {
        std.debug.assert(n <= 64);
        if (i >= n) return;
        if (disabled) |d| if (i < d.len and d[i]) return;
        const bit = @as(u64, 1) << @intCast(i);
        switch (mode) {
            .multiple => s.pressed ^= bit,
            .single => s.pressed = if (s.pressed == bit) (if (s.allow_empty) 0 else bit) else bit,
        }
        s.nav.highlight = i;
    }
    pub fn count(s: State) usize {
        return @popCount(s.pressed);
    }
};

test "single and multiple" {
    var s = State{};
    s.activate(.single, 1, 3, null);
    s.activate(.single, 2, 3, null);
    try std.testing.expect(!s.isOn(1) and s.isOn(2));
    s.activate(.single, 2, 3, null);
    try std.testing.expectEqual(@as(usize, 0), s.count());
    s.activate(.multiple, 0, 3, null);
    s.activate(.multiple, 2, 3, &.{ false, false, true });
    try std.testing.expectEqual(@as(usize, 1), s.count());
}
