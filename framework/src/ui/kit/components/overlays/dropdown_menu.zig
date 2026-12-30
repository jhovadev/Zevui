//! Dropdown Menu — trigger-anchored menu with checkbox/radio items, submenus (stack),
//! shortcuts and typeahead. Built on the shared menu primitive + placement.
const std = @import("std");
const menu = @import("../../primitives/menu.zig");
const placement = @import("../../primitives/placement.zig");
const g = @import("../../core/geometry.zig");

pub const max_depth = 4;

pub const State = struct {
    open: bool = false,
    stack: [max_depth]menu.Menu = @splat(.{}),
    /// Which child menu is open at each level (index into the app's menu table).
    path: [max_depth]u16 = @splat(0),
    depth: usize = 0,

    pub fn toggle(s: *State) void {
        s.open = !s.open;
        s.depth = 0;
        s.stack[0] = .{};
    }
    /// `tables[path[d]]` is the item list at depth d; children index into `tables`.
    pub fn key(s: *State, k: menu.Key, tables: []const []const menu.Item, checked: []const []bool) menu.Event {
        if (!s.open) {
            if (k == .down or k == .enter) {
                s.open = true;
                _ = s.stack[0].key(.home, tables[0], checked[0]);
            }
            return .none;
        }
        const t = s.path[s.depth];
        const ev = s.stack[s.depth].key(k, tables[t], checked[t]);
        switch (ev) {
            .open_submenu => |i| if (s.depth + 1 < max_depth) {
                s.depth += 1;
                s.path[s.depth] = tables[t][i].child;
                s.stack[s.depth] = .{};
                _ = s.stack[s.depth].key(.home, tables[s.path[s.depth]], checked[s.path[s.depth]]);
            },
            .close_submenu => s.depth -|= 1,
            .close => {
                if (s.depth > 0) s.depth -= 1 else s.open = false;
            },
            .activated => s.open = false,
            else => {},
        }
        return ev;
    }
};

pub fn submenuRect(item: g.Rect, size: g.Size, viewport: g.Rect) g.Rect {
    return placement.compute(item, size, viewport, .{ .side = .right, .offset = -4 }).rect;
}

test "submenu stack and checkbox keeps open" {
    const root = [_]menu.Item{ .{ .kind = .checkbox, .label = "Wrap" }, .{ .kind = .submenu, .label = "Theme", .child = 1 } };
    const themes = [_]menu.Item{ .{ .kind = .radio, .label = "Graphite", .group = 1 }, .{ .kind = .radio, .label = "Light", .group = 1 } };
    var c0 = [_]bool{ false, false };
    var c1 = [_]bool{ true, false };
    const tables = [_][]const menu.Item{ &root, &themes };
    const checked = [_][]bool{ &c0, &c1 };
    var s = State{};
    _ = s.key(.down, &tables, &checked);
    _ = s.key(.enter, &tables, &checked);
    try std.testing.expect(s.open and c0[0]);
    _ = s.key(.down, &tables, &checked);
    _ = s.key(.right, &tables, &checked);
    try std.testing.expectEqual(@as(usize, 1), s.depth);
    _ = s.key(.down, &tables, &checked);
    _ = s.key(.enter, &tables, &checked);
    try std.testing.expect(c1[1] and !c1[0]);
    _ = s.key(.escape, &tables, &checked);
    try std.testing.expectEqual(@as(usize, 0), s.depth);
    _ = s.key(.escape, &tables, &checked);
    try std.testing.expect(!s.open);
}
