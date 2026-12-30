//! Context Menu — right-click / Shift+F10 / Menu-key menu at the pointer; clamps into the
//! window and flips submenus. Reuses Dropdown Menu's stack.
const std = @import("std");
const dropdown = @import("dropdown_menu.zig");
const g = @import("../../core/geometry.zig");

pub const State = struct {
    dd: dropdown.State = .{},
    at: g.Point = .{},

    pub fn openAt(s: *State, p: g.Point) void {
        s.at = p;
        s.dd.open = true;
        s.dd.depth = 0;
        s.dd.stack[0] = .{};
    }
    /// Keyboard invocation opens at the focused element's bottom-left.
    pub fn openFromKeyboard(s: *State, focused: g.Rect) void {
        s.openAt(.{ .x = focused.x, .y = focused.bottom() });
    }
};

/// Menu rect at pointer, flipped to the left/up when it would overflow.
pub fn rect(at: g.Point, size: g.Size, viewport: g.Rect) g.Rect {
    var r = g.Rect{ .x = at.x, .y = at.y, .w = size.w, .h = size.h };
    if (r.right() > viewport.right()) r.x = at.x - size.w;
    if (r.bottom() > viewport.bottom()) r.y = at.y - size.h;
    return r.clampInto(viewport);
}

test "context menu flips at edges" {
    const vp = g.Rect{ .w = 800, .h = 600 };
    const r = rect(.{ .x = 790, .y = 590 }, .{ .w = 200, .h = 150 }, vp);
    try std.testing.expectEqual(@as(f32, 590), r.x);
    try std.testing.expectEqual(@as(f32, 440), r.y);
    var s = State{};
    s.openFromKeyboard(.{ .x = 5, .y = 5, .w = 10, .h = 10 });
    try std.testing.expect(s.dd.open and s.at.y == 15);
}
