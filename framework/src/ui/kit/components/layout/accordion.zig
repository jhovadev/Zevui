//! Accordion — vertically stacked disclosures. Single (optionally collapsible) or multiple mode.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;
const ListNav = @import("../../primitives/list_nav.zig");

pub const Mode = enum { single, multiple };

pub fn Accordion(comptime max_items: usize) type {
    return struct {
        const Self = @This();
        items: [max_items]Disclosure = @splat(.{}),
        mode: Mode = .single,
        /// Single mode: whether the open item can be closed by clicking it.
        collapsible: bool = true,
        nav: ListNav.Navigator = .{ .wrap = true },

        pub fn toggle(a: *Self, i: usize) void {
            const opening = !a.items[i].open;
            if (a.mode == .single) {
                if (!opening and !a.collapsible) return;
                for (&a.items, 0..) |*d, j| if (j != i) {
                    _ = d.set(false);
                };
            }
            _ = a.items[i].set(opening);
        }
        pub fn isOpen(a: Self, i: usize) bool {
            return a.items[i].open;
        }
        pub fn advance(a: *Self, dt_us: u64) void {
            for (&a.items) |*d| d.advance(dt_us);
        }
        pub fn openCount(a: Self) usize {
            var n: usize = 0;
            for (a.items) |d| n += @intFromBool(d.open);
            return n;
        }
    };
}

test "single mode closes siblings, non-collapsible keeps one open" {
    var a = Accordion(3){ .collapsible = false };
    a.toggle(0);
    a.toggle(2);
    try std.testing.expect(!a.isOpen(0) and a.isOpen(2));
    a.toggle(2);
    try std.testing.expect(a.isOpen(2));
    var m = Accordion(3){ .mode = .multiple };
    m.toggle(0);
    m.toggle(1);
    try std.testing.expectEqual(@as(usize, 2), m.openCount());
}
