//! Select — popover listbox with groups, typeahead, optional search, placement and
//! "item-aligned" positioning (selected item overlays the trigger).
const std = @import("std");
const ListNav = @import("../../primitives/list_nav.zig");
const placement = @import("../../primitives/placement.zig");
const g = @import("../../core/geometry.zig");

pub const Option = struct { label: []const u8, group: []const u8 = "", disabled: bool = false };

pub const State = struct {
    open: bool = false,
    selected: ?usize = null,
    nav: ListNav.Navigator = .{ .wrap = false },

    pub fn openList(s: *State) void {
        s.open = true;
        s.nav.highlight = s.selected;
    }
    pub fn close(s: *State) void {
        s.open = false;
    }
    pub fn key(s: *State, k: enum { up, down, home, end, enter, escape, space }, opts: []const Option, now: u64) void {
        var dis: [256]bool = undefined;
        const n = @min(opts.len, dis.len);
        for (opts[0..n], 0..) |o, i| dis[i] = o.disabled;
        if (!s.open) {
            if (k == .down or k == .up or k == .enter or k == .space) s.openList();
            if (s.nav.highlight == null) _ = s.nav.move(.first, n, dis[0..n]);
            return;
        }
        switch (k) {
            .down => _ = s.nav.move(.next, n, dis[0..n]),
            .up => _ = s.nav.move(.prev, n, dis[0..n]),
            .home => _ = s.nav.move(.first, n, dis[0..n]),
            .end => _ = s.nav.move(.last, n, dis[0..n]),
            .enter, .space => {
                if (s.nav.highlight) |h| s.selected = h;
                s.close();
            },
            .escape => s.close(),
        }
        _ = now;
    }
    pub fn typeahead(s: *State, ch: u8, now: u64, labels: []const []const u8) void {
        const h = s.nav.typeahead(ch, now, labels, null) orelse return;
        if (!s.open) s.selected = h; // closed: typeahead changes value directly
    }
};

/// Item-aligned position: list shifted so the selected row sits over the trigger.
pub fn itemAligned(trigger: g.Rect, list_size: g.Size, row_h: f32, selected: ?usize, viewport: g.Rect) g.Rect {
    const idx: f32 = @floatFromInt(selected orelse 0);
    const r = g.Rect{ .x = trigger.x, .y = trigger.y - idx * row_h - 4, .w = @max(trigger.w, list_size.w), .h = list_size.h };
    return r.clampInto(viewport);
}
pub fn popper(trigger: g.Rect, list_size: g.Size, viewport: g.Rect) placement.Result {
    return placement.compute(trigger, .{ .w = @max(trigger.w, list_size.w), .h = list_size.h }, viewport, .{});
}

test "select keyboard + typeahead + aligned" {
    const opts = [_]Option{ .{ .label = "Apple" }, .{ .label = "Banana", .disabled = true }, .{ .label = "Cherry" } };
    var s = State{};
    s.key(.down, &opts, 0);
    try std.testing.expect(s.open);
    s.key(.down, &opts, 0);
    s.key(.enter, &opts, 0);
    try std.testing.expectEqual(@as(?usize, 2), s.selected);
    s.typeahead('a', 5000, &.{ "Apple", "Banana", "Cherry" });
    try std.testing.expectEqual(@as(?usize, 0), s.selected);
    const r = itemAligned(.{ .x = 10, .y = 200, .w = 120, .h = 28 }, .{ .w = 100, .h = 90 }, 28, 2, .{ .w = 800, .h = 600 });
    try std.testing.expectEqual(@as(f32, 200 - 56 - 4), r.y);
    try std.testing.expectEqual(@as(f32, 120), r.w);
}
