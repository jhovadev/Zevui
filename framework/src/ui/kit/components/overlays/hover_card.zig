//! Hover Card — rich preview on hover with open/close delays; stays open while the pointer
//! travels into the card (grace corridor); keyboard focus opens it.
const std = @import("std");
const HoverIntent = @import("../../primitives/hover_intent.zig").HoverIntent;
const g = @import("../../core/geometry.zig");

pub const State = struct {
    intent: HoverIntent = .{ .open_delay_ms = 700, .close_delay_ms = 300 },

    pub fn update(s: *State, pointer: g.Point, trigger: g.Rect, card: ?g.Rect, focused: bool, now: u64) bool {
        var hot = trigger.contains(pointer);
        if (card) |c| hot = hot or c.contains(pointer) or inCorridor(pointer, trigger, c);
        return s.intent.update(hot, focused, now);
    }
};

/// Rectangle spanning the gap between trigger and card so diagonal travel doesn't close it.
pub fn inCorridor(p: g.Point, a: g.Rect, b: g.Rect) bool {
    const x0 = @min(a.x, b.x);
    const x1 = @max(a.right(), b.right());
    const y0 = @min(a.bottom(), b.bottom());
    const y1 = @max(a.y, b.y);
    if (y1 <= y0) return false;
    return p.x >= x0 and p.x <= x1 and p.y >= y0 and p.y <= y1;
}

test "corridor keeps card open" {
    var s = State{};
    const trig = g.Rect{ .x = 10, .y = 10, .w = 60, .h = 20 };
    const card = g.Rect{ .x = 10, .y = 40, .w = 200, .h = 120 };
    _ = s.update(.{ .x = 20, .y = 20 }, trig, null, false, 0);
    try std.testing.expect(s.update(.{ .x = 20, .y = 20 }, trig, null, false, 700));
    try std.testing.expect(s.update(.{ .x = 150, .y = 35 }, trig, card, false, 800)); // in gap
    try std.testing.expect(s.update(.{ .x = 500, .y = 500 }, trig, card, false, 900));
    try std.testing.expect(!s.update(.{ .x = 500, .y = 500 }, trig, card, false, 1300));
}
