//! Menu model shared by Dropdown Menu, Context Menu, Menubar and Command-like menus:
//! actions, checkbox/radio items, labels, separators, submenus, shortcuts, typeahead.
const std = @import("std");
const ListNav = @import("list_nav.zig");

pub const Kind = enum { action, checkbox, radio, label, separator, submenu };

pub const Item = struct {
    kind: Kind = .action,
    label: []const u8 = "",
    shortcut: []const u8 = "",
    disabled: bool = false,
    destructive: bool = false,
    /// For radio items: group id. For submenu: index of child menu in `Menu.children`.
    group: u16 = 0,
    child: u16 = 0,
};

pub fn focusable(it: Item) bool {
    return !it.disabled and it.kind != .label and it.kind != .separator;
}

pub const Event = union(enum) {
    none,
    activated: usize,
    toggled: struct { index: usize, checked: bool },
    radio: struct { index: usize, group: u16 },
    open_submenu: usize,
    close_submenu,
    close,
};

pub const Key = enum { up, down, home, end, left, right, enter, escape };

/// Caller-owned state for one menu level. `checked` is caller memory indexed like items.
pub const Menu = struct {
    nav: ListNav.Navigator = .{},
    open_sub: ?usize = null,

    fn mask(items: []const Item, buf: []bool) []const bool {
        const n = @min(items.len, buf.len);
        for (items[0..n], buf[0..n]) |it, *b| b.* = !focusable(it);
        return buf[0..n];
    }

    pub fn key(m: *Menu, k: Key, items: []const Item, checked: []bool) Event {
        var mb: [256]bool = undefined;
        const dis = mask(items, &mb);
        switch (k) {
            .down => _ = m.nav.move(.next, items.len, dis),
            .up => _ = m.nav.move(.prev, items.len, dis),
            .home => _ = m.nav.move(.first, items.len, dis),
            .end => _ = m.nav.move(.last, items.len, dis),
            .right => if (m.nav.highlight) |h| if (items[h].kind == .submenu) {
                m.open_sub = h;
                return .{ .open_submenu = h };
            },
            .left => return .close_submenu,
            .escape => return .close,
            .enter => if (m.nav.highlight) |h| return m.activate(h, items, checked),
        }
        return .none;
    }

    pub fn activate(m: *Menu, i: usize, items: []const Item, checked: []bool) Event {
        const it = items[i];
        if (!focusable(it)) return .none;
        switch (it.kind) {
            .checkbox => {
                checked[i] = !checked[i];
                return .{ .toggled = .{ .index = i, .checked = checked[i] } };
            },
            .radio => {
                for (items, 0..) |o, j| if (o.kind == .radio and o.group == it.group) {
                    checked[j] = j == i;
                };
                return .{ .radio = .{ .index = i, .group = it.group } };
            },
            .submenu => {
                m.open_sub = i;
                return .{ .open_submenu = i };
            },
            else => return .{ .activated = i },
        }
    }
};

test "menu navigation, checkbox and radio groups" {
    const items = [_]Item{
        .{ .kind = .label, .label = "View" },
        .{ .kind = .checkbox, .label = "Status bar" },
        .{ .kind = .separator },
        .{ .kind = .radio, .label = "Top", .group = 1 },
        .{ .kind = .radio, .label = "Bottom", .group = 1 },
        .{ .kind = .submenu, .label = "More" },
        .{ .label = "Delete", .destructive = true, .disabled = true },
    };
    var checked: [items.len]bool = @splat(false);
    var m = Menu{};
    _ = m.key(.down, &items, &checked);
    try std.testing.expectEqual(@as(?usize, 1), m.nav.highlight);
    try std.testing.expect(m.key(.enter, &items, &checked).toggled.checked);
    _ = m.key(.down, &items, &checked);
    try std.testing.expectEqual(@as(?usize, 3), m.nav.highlight);
    _ = m.activate(4, &items, &checked);
    _ = m.activate(3, &items, &checked);
    try std.testing.expect(checked[3] and !checked[4]);
    _ = m.key(.end, &items, &checked);
    try std.testing.expectEqual(@as(?usize, 5), m.nav.highlight);
    try std.testing.expectEqual(@as(usize, 5), m.key(.right, &items, &checked).open_submenu);
}
