//! Drawer — bottom (or side) panel with drag handle, snap points, velocity-aware dismiss
//! and background scale effect.
const std = @import("std");
const modal = @import("../../primitives/modal.zig");

pub const Options = struct {
    /// Snap points as fractions of window height, ascending (e.g. {0.4, 0.9}).
    snaps: []const f32 = &.{0.5},
    dismiss_velocity: f32 = 1.2, // px per ms downward
    dismiss_fraction: f32 = 0.5, // dragged below this fraction of the lowest snap → close
};

pub const State = struct {
    m: modal.Modal = .{},
    snap: usize = 0,
    drag_px: f32 = 0,
    dragging: bool = false,

    pub fn open(s: *State, snap: usize) void {
        s.snap = snap;
        s.m.show();
    }
    pub fn beginDrag(s: *State) void {
        s.dragging = true;
        s.drag_px = 0;
    }
    pub fn drag(s: *State, dy: f32) void {
        s.drag_px = @max(s.drag_px + dy, -400); // rubber-band upward limited
    }
    /// Release: pick the nearest snap to the current height, or dismiss.
    pub fn release(s: *State, o: Options, window_h: f32, velocity: f32) void {
        s.dragging = false;
        defer s.drag_px = 0;
        const h = o.snaps[s.snap] * window_h - s.drag_px;
        if (velocity > o.dismiss_velocity or h < o.snaps[0] * window_h * o.dismiss_fraction) {
            _ = s.m.requestClose(.programmatic);
            return;
        }
        var best: usize = 0;
        for (o.snaps, 0..) |f, i| if (@abs(f * window_h - h) < @abs(o.snaps[best] * window_h - h)) {
            best = i;
        };
        s.snap = best;
    }
    pub fn height(s: State, o: Options, window_h: f32) f32 {
        return @max(0, o.snaps[s.snap] * window_h * s.m.vis.progress() - s.drag_px);
    }
    /// Background content scale while the drawer is open (0.96 at full open).
    pub fn backgroundScale(s: State) f32 {
        return 1 - 0.04 * s.m.vis.progress();
    }
};

test "snap and dismiss" {
    const o = Options{ .snaps = &.{ 0.4, 0.9 } };
    var s = State{};
    s.open(0);
    s.m.vis.advance(1_000_000);
    s.beginDrag();
    s.drag(-300); // 700px is nearer 900 than 400
    s.release(o, 1000, 0);
    try std.testing.expectEqual(@as(usize, 1), s.snap);
    s.beginDrag();
    s.drag(850);
    s.release(o, 1000, 0.1);
    try std.testing.expect(!s.m.isOpen());
}
