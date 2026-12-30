//! Suggestion — row of prompt chips; clicking fills/sends; horizontal overflow scrolls;
//! keyboard roving focus.
const std = @import("std");
const ListNav = @import("../../primitives/list_nav.zig");
const Scroll = @import("../../primitives/scroll.zig").Scroll;

pub const Mode = enum { fill, send };
pub const State = struct {
    nav: ListNav.Navigator = .{ .wrap = false },
    scroll: Scroll = .{},
    /// Ensures the focused chip is visible inside the horizontal scroller.
    pub fn reveal(s: *State, chip_x: f32, chip_w: f32) void {
        if (chip_x < s.scroll.offset) s.scroll.scrollTo(chip_x) else if (chip_x + chip_w > s.scroll.offset + s.scroll.viewport) s.scroll.scrollTo(chip_x + chip_w - s.scroll.viewport);
    }
    pub fn pick(s: *State, i: usize) usize {
        s.nav.highlight = i;
        return i;
    }
};

test "reveal chip" {
    var s = State{};
    s.scroll.resize(1000, 300);
    s.reveal(500, 120);
    try std.testing.expectEqual(@as(f32, 320), s.scroll.offset);
    s.reveal(100, 50);
    try std.testing.expectEqual(@as(f32, 100), s.scroll.offset);
}
