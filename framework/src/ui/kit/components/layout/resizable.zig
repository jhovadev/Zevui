//! Resizable — panel group with draggable handles and min/max constraints (percentages).
const std = @import("std");

pub const Panel = struct { size: f32, min: f32 = 0, max: f32 = 100, collapsible: bool = false, collapsed_size: f32 = 0 };

pub fn Group(comptime n: usize) type {
    return struct {
        const Self = @This();
        panels: [n]Panel,
        /// Snapshot of sizes at drag start (so drags are not cumulative-error prone).
        drag_start: ?[n]f32 = null,
        drag_handle: usize = 0,

        pub fn init(panels: [n]Panel) Self {
            var s = Self{ .panels = panels };
            s.normalize();
            return s;
        }
        pub fn normalize(s: *Self) void {
            const sum = s.total();
            if (sum <= 0) return;
            for (&s.panels) |*p| p.size = p.size * 100 / sum;
        }
        pub fn beginDrag(s: *Self, handle: usize) void {
            std.debug.assert(handle + 1 < n);
            var snap: [n]f32 = undefined;
            for (s.panels, 0..) |p, i| snap[i] = p.size;
            s.drag_start = snap;
            s.drag_handle = handle;
        }
        /// `delta_pct`: pointer delta since drag start, as % of the group size.
        pub fn drag(s: *Self, delta_pct: f32) void {
            const snap = s.drag_start orelse return;
            for (&s.panels, snap) |*p, v| p.size = v;
            s.resizeAt(s.drag_handle, delta_pct);
        }
        pub fn endDrag(s: *Self) void {
            s.drag_start = null;
        }
        /// Keyboard: arrow keys move the focused handle by `step` %.
        pub fn keyStep(s: *Self, handle: usize, step: f32) void {
            s.resizeAt(handle, step);
        }
        /// Moves the boundary after panel `h`, borrowing from neighbors in order (cascade).
        fn resizeAt(s: *Self, h: usize, delta: f32) void {
            if (delta == 0) return;
            const grow = if (delta > 0) h else h + 1;
            var need = @abs(delta);
            // how much can the growing side take
            const room = s.panels[grow].max - s.panels[grow].size;
            need = @min(need, room);
            // shrink panels on the other side, nearest first
            var taken: f32 = 0;
            if (delta > 0) {
                var i = h + 1;
                while (i < n and taken < need) : (i += 1) taken += s.shrink(i, need - taken);
            } else {
                var i: isize = @intCast(h);
                while (i >= 0 and taken < need) : (i -= 1) taken += s.shrink(@intCast(i), need - taken);
            }
            s.panels[grow].size += taken;
        }
        fn shrink(s: *Self, i: usize, amt: f32) f32 {
            const p = &s.panels[i];
            const can = p.size - p.min;
            if (can >= amt) {
                p.size -= amt;
                return amt;
            }
            if (p.collapsible and p.size > p.collapsed_size) {
                const d = p.size - p.collapsed_size;
                p.size = p.collapsed_size;
                return d;
            }
            p.size = p.min;
            return @max(0, can);
        }
        pub fn total(s: Self) f32 {
            var t: f32 = 0;
            for (s.panels) |p| t += p.size;
            return t;
        }
    };
}

test "constraints respected and sum preserved" {
    var g = Group(3).init(.{ .{ .size = 25, .min = 10 }, .{ .size = 50, .min = 20 }, .{ .size = 25, .min = 10, .max = 40 } });
    g.beginDrag(1);
    g.drag(30); // boundary right: panel 1 grows, panel 2 stops at its min
    try std.testing.expectApproxEqAbs(@as(f32, 10), g.panels[2].size, 1e-4);
    try std.testing.expectApproxEqAbs(@as(f32, 65), g.panels[1].size, 1e-4);
    g.drag(-80); // from snapshot: panel 2 grows only to its max 40
    try std.testing.expectApproxEqAbs(@as(f32, 40), g.panels[2].size, 1e-4);
    try std.testing.expectApproxEqAbs(@as(f32, 35), g.panels[1].size, 1e-4);
    try std.testing.expectApproxEqAbs(@as(f32, 100), g.total(), 1e-3);
    g.endDrag();
    g.keyStep(0, -100);
    try std.testing.expectApproxEqAbs(@as(f32, 10), g.panels[0].size, 1e-4);
    try std.testing.expectApproxEqAbs(@as(f32, 100), g.total(), 1e-3);
}
