//! Popover — anchored floating panel with flip/shift placement, arrow position, dismiss on
//! Escape/outside, and optional modal behavior.
const std = @import("std");
const placement = @import("../../primitives/placement.zig");
const g = @import("../../core/geometry.zig");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const Options = struct { place: placement.Options = .{}, modal: bool = false, close_on_outside: bool = true };

pub const State = struct {
    d: Disclosure = .{},
    pub fn toggle(s: *State) void {
        s.d.toggle();
    }
    pub fn dismiss(s: *State, o: Options, why: enum { escape, outside, trigger }) void {
        if (why == .outside and !o.close_on_outside) return;
        _ = s.d.set(false);
    }
    pub fn isOpen(s: State) bool {
        return s.d.open;
    }
};

pub const Layout = struct { rect: g.Rect, side: g.Side, arrow: g.Point };
pub fn layout(anchor: g.Rect, size: g.Size, viewport: g.Rect, o: Options) Layout {
    const r = placement.compute(anchor, size, viewport, o.place);
    const cx = std.math.clamp(anchor.x + anchor.w / 2, r.rect.x + 12, r.rect.right() - 12);
    const cy = std.math.clamp(anchor.y + anchor.h / 2, r.rect.y + 12, r.rect.bottom() - 12);
    const arrow: g.Point = switch (r.side) {
        .bottom => .{ .x = cx, .y = r.rect.y },
        .top => .{ .x = cx, .y = r.rect.bottom() },
        .right => .{ .x = r.rect.x, .y = cy },
        .left => .{ .x = r.rect.right(), .y = cy },
    };
    return .{ .rect = r.rect, .side = r.side, .arrow = arrow };
}

test "popover arrow tracks anchor after shift" {
    const l = layout(.{ .x = 760, .y = 10, .w = 30, .h = 20 }, .{ .w = 240, .h = 100 }, .{ .w = 800, .h = 600 }, .{});
    try std.testing.expectEqual(g.Side.bottom, l.side);
    try std.testing.expectEqual(@as(f32, 775), l.arrow.x);
    var s = State{};
    s.toggle();
    s.dismiss(.{ .close_on_outside = false }, .outside);
    try std.testing.expect(s.isOpen());
}
