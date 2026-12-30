//! Combobox — searchable select: text query + fuzzy filtering + listbox navigation,
//! single or multiple (chips) selection, optional "create" entry for free values.
const std = @import("std");
const fuzzy = @import("../../primitives/fuzzy.zig");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;
const ListNav = @import("../../primitives/list_nav.zig");

pub fn Combobox(comptime max_results: usize) type {
    return struct {
        const Self = @This();
        query: TextBuffer(96) = .{},
        open: bool = false,
        hits: [max_results]fuzzy.Hit = undefined,
        hit_len: usize = 0,
        nav: ListNav.Navigator = .{ .wrap = false },
        /// Single mode: selected index. Multiple: bitset (≤ 64 options).
        selected: ?usize = null,
        multi: u64 = 0,
        multiple: bool = false,
        allow_create: bool = false,

        pub fn filter(c: *Self, labels: []const []const u8) void {
            c.hit_len = fuzzy.filter(c.query.text(), labels, &c.hits).len;
            c.nav.highlight = if (c.hit_len > 0) 0 else null;
            c.open = true;
        }
        pub fn results(c: *const Self) []const fuzzy.Hit {
            return c.hits[0..c.hit_len];
        }
        /// "Create “query”" row is offered when nothing matches exactly.
        pub fn offerCreate(c: *const Self, labels: []const []const u8) bool {
            if (!c.allow_create or c.query.len == 0) return false;
            for (labels) |l| if (std.ascii.eqlIgnoreCase(l, c.query.text())) return false;
            return true;
        }
        pub fn move(c: *Self, k: ListNav.Key) void {
            if (!c.open) {
                c.open = true;
                return;
            }
            _ = c.nav.move(k, c.hit_len, null);
        }
        pub const Commit = union(enum) { none, picked: usize, create: []const u8 };
        pub fn enter(c: *Self, labels: []const []const u8) Commit {
            const h = c.nav.highlight orelse {
                if (c.offerCreate(labels)) return .{ .create = c.query.text() };
                return .none;
            };
            const idx = c.hits[h].index;
            if (c.multiple) {
                std.debug.assert(idx < 64);
                c.multi ^= @as(u64, 1) << @intCast(idx);
                c.query.clear(); // keep list open for more picks
            } else {
                c.selected = idx;
                c.query.setText(labels[idx]);
                c.open = false;
            }
            return .{ .picked = idx };
        }
        pub fn isPicked(c: Self, i: usize) bool {
            return if (c.multiple) (c.multi >> @intCast(i)) & 1 == 1 else c.selected == i;
        }
        /// Backspace on an empty query removes the last chip (multiple mode).
        pub fn backspaceEmpty(c: *Self) void {
            if (!c.multiple or c.query.len != 0 or c.multi == 0) return;
            const hi: u6 = @intCast(63 - @clz(c.multi));
            c.multi &= ~(@as(u64, 1) << hi);
        }
        pub fn escape(c: *Self, labels: []const []const u8) void {
            c.open = false;
            if (!c.multiple) c.query.setText(if (c.selected) |s| labels[s] else "");
        }
    };
}

test "combobox single, multiple, create" {
    const labels = [_][]const u8{ "Zig", "Kotlin", "Rust", "Python" };
    var c = Combobox(8){};
    _ = c.query.insert("ko");
    c.filter(&labels);
    try std.testing.expectEqual(@as(usize, 1), c.results().len);
    try std.testing.expectEqual(@as(usize, 1), c.enter(&labels).picked);
    try std.testing.expectEqualStrings("Kotlin", c.query.text());
    var m = Combobox(8){ .multiple = true, .allow_create = true };
    m.filter(&labels);
    _ = m.enter(&labels);
    m.move(.next);
    _ = m.enter(&labels);
    try std.testing.expect(m.isPicked(0) and m.isPicked(1));
    m.backspaceEmpty();
    try std.testing.expect(!m.isPicked(1));
    _ = m.query.insert("Gleam");
    m.filter(&labels);
    try std.testing.expectEqualStrings("Gleam", m.enter(&labels).create);
}
