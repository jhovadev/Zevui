//! Collapsible — single disclosure with trigger; thin semantic wrapper over Disclosure.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const State = struct {
    d: Disclosure = .{},
    disabled: bool = false,
    pub fn init(open: bool) State {
        return .{ .d = Disclosure.init(open) };
    }
    pub fn trigger(s: *State) bool {
        if (s.disabled) return false;
        s.d.toggle();
        return true;
    }
    pub fn isOpen(s: State) bool {
        return s.d.open;
    }
    /// Height to allocate this frame for content of natural height `h`.
    pub fn contentHeight(s: State, h: f32) f32 {
        return h * s.d.progress();
    }
};

test "collapsible height animates" {
    var s = State{};
    _ = s.trigger();
    try std.testing.expectEqual(@as(f32, 0), s.contentHeight(100));
    s.d.advance(1_000_000);
    try std.testing.expectEqual(@as(f32, 100), s.contentHeight(100));
}
