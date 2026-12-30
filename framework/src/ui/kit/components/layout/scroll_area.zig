//! Scroll Area — custom-styled scrollbars over the Scroll model, both axes, with thumb dragging.
const std = @import("std");
const Scroll = @import("../../primitives/scroll.zig").Scroll;

pub const Visibility = enum { auto, always, hover };

pub const State = struct {
    y: Scroll = .{},
    x: Scroll = .{},
    visibility: Visibility = .hover,
    drag: ?struct { axis: enum { x, y }, grab_offset: f32, start: f32 } = null,

    pub fn wheel(s: *State, dx: f32, dy: f32) void {
        s.x.scrollBy(dx);
        s.y.scrollBy(dy);
    }
    /// Map a thumb drag position (in track coordinates) to a scroll offset.
    pub fn dragThumbY(s: *State, pointer: f32, track: f32, min_thumb: f32) void {
        const th = s.y.thumb(track, min_thumb) orelse return;
        const d = s.drag orelse {
            s.drag = .{ .axis = .y, .grab_offset = pointer - th.pos, .start = s.y.offset };
            return;
        };
        const usable = track - th.len;
        if (usable <= 0) return;
        s.y.scrollTo((pointer - d.grab_offset) / usable * s.y.maxOffset());
    }
    pub fn endDrag(s: *State) void {
        s.drag = null;
    }
    pub fn showBarY(s: State, hovered: bool) bool {
        if (s.y.content <= s.y.viewport) return false;
        return switch (s.visibility) {
            .always, .auto => true,
            .hover => hovered or s.drag != null,
        };
    }
};

test "thumb drag maps to offset" {
    var s = State{};
    s.y.resize(1000, 100);
    s.dragThumbY(5, 100, 10); // grab at thumb pos 0 + 5
    s.dragThumbY(50, 100, 10);
    try std.testing.expectApproxEqAbs(@as(f32, 450), s.y.offset, 0.5);
    try std.testing.expect(s.showBarY(false)); // dragging
    s.endDrag();
    try std.testing.expect(!s.showBarY(false));
}
