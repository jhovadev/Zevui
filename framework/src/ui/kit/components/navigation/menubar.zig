//! Menubar — horizontal row of menus (File, Edit…). Left/Right move between menus while open;
//! hovering another trigger switches menus when one is already open. Reuses menu primitive.
const std = @import("std");
const menu = @import("../../primitives/menu.zig");

pub const State = struct {
    open: ?usize = null,
    focused_trigger: usize = 0,
    menus: [12]menu.Menu = @splat(.{}),

    pub fn clickTrigger(s: *State, i: usize) void {
        s.open = if (s.open == i) null else i;
        s.focused_trigger = i;
        if (s.open != null) s.menus[i].nav.highlight = null;
    }
    pub fn hoverTrigger(s: *State, i: usize) void {
        if (s.open != null and s.open != i) {
            s.open = i;
            s.focused_trigger = i;
            s.menus[i].nav.highlight = null;
        }
    }
    /// Routes a key to the open menu; handles menu-to-menu traversal.
    pub fn key(s: *State, k: menu.Key, menus: []const []const menu.Item, checked: [][]bool) menu.Event {
        const n = menus.len;
        const cur = s.open orelse {
            switch (k) {
                .right => s.focused_trigger = (s.focused_trigger + 1) % n,
                .left => s.focused_trigger = (s.focused_trigger + n - 1) % n,
                .down, .enter => {
                    s.open = s.focused_trigger;
                    _ = s.menus[s.focused_trigger].key(.home, menus[s.focused_trigger], checked[s.focused_trigger]);
                },
                else => {},
            }
            return .none;
        };
        const ev = s.menus[cur].key(k, menus[cur], checked[cur]);
        switch (ev) {
            .close => s.open = null,
            .close_submenu => {
                s.open = (cur + n - 1) % n;
                s.focused_trigger = s.open.?;
            },
            .none => if (k == .right) {
                s.open = (cur + 1) % n;
                s.focused_trigger = s.open.?;
            },
            .activated => s.open = null,
            else => {},
        }
        return ev;
    }
};

test "menubar traversal" {
    const file = [_]menu.Item{ .{ .label = "New" }, .{ .label = "Open" } };
    const edit = [_]menu.Item{ .{ .label = "Undo" }, .{ .kind = .submenu, .label = "Find" } };
    const menus = [_][]const menu.Item{ &file, &edit };
    var c0 = [_]bool{ false, false };
    var c1 = [_]bool{ false, false };
    var checked = [_][]bool{ &c0, &c1 };
    var s = State{};
    _ = s.key(.down, &menus, &checked);
    try std.testing.expectEqual(@as(?usize, 0), s.open);
    _ = s.key(.right, &menus, &checked);
    try std.testing.expectEqual(@as(?usize, 1), s.open);
    s.hoverTrigger(0);
    try std.testing.expectEqual(@as(?usize, 0), s.open);
    _ = s.key(.down, &menus, &checked);
    try std.testing.expectEqual(@as(usize, 0), s.key(.enter, &menus, &checked).activated);
    try std.testing.expectEqual(@as(?usize, null), s.open);
}
