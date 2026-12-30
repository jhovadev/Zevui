//! Command — command palette: fuzzy-ranked items across groups, keyboard navigation,
//! shortcuts, empty state, recent items boost. Usable inline or inside a Dialog (Ctrl+K).
const std = @import("std");
const fuzzy = @import("../../primitives/fuzzy.zig");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;
const ListNav = @import("../../primitives/list_nav.zig");

pub const Entry = struct {
    label: []const u8,
    group: []const u8 = "",
    keywords: []const u8 = "",
    shortcut: []const u8 = "",
    disabled: bool = false,
};

pub fn Command(comptime max_results: usize) type {
    return struct {
        const Self = @This();
        query: TextBuffer(128) = .{},
        hits: [max_results]fuzzy.Hit = undefined,
        hit_len: usize = 0,
        nav: ListNav.Navigator = .{ .wrap = true },
        recent: [8]u32 = undefined,
        recent_len: usize = 0,

        fn entryScore(q: []const u8, e: Entry) ?i32 {
            const a = fuzzy.score(q, e.label);
            const b = if (e.keywords.len > 0) fuzzy.score(q, e.keywords) else null;
            if (a == null and b == null) return null;
            return @max(a orelse -1000, (b orelse -1000) - 2);
        }
        /// Recompute results; call after the query changes.
        pub fn update(c: *Self, entries: []const Entry) void {
            const q = c.query.text();
            c.hit_len = 0;
            for (entries, 0..) |e, i| {
                var s = entryScore(q, e) orelse continue;
                for (c.recent[0..c.recent_len], 0..) |r, k| if (r == i) {
                    s += @intCast(8 - k);
                };
                const h = fuzzy.Hit{ .index = @intCast(i), .score = s };
                if (c.hit_len < max_results) {
                    c.hits[c.hit_len] = h;
                    c.hit_len += 1;
                } else {
                    var worst: usize = 0;
                    for (c.hits[0..c.hit_len], 0..) |x, k| if (x.score < c.hits[worst].score) {
                        worst = k;
                    };
                    if (s > c.hits[worst].score) c.hits[worst] = h;
                }
            }
            // when query empty keep source order (groups stay together); otherwise rank
            if (q.len > 0) std.sort.insertion(fuzzy.Hit, c.hits[0..c.hit_len], {}, struct {
                fn lt(_: void, a: fuzzy.Hit, b: fuzzy.Hit) bool {
                    return a.score > b.score or (a.score == b.score and a.index < b.index);
                }
            }.lt);
            c.nav.highlight = null;
            var dis: [max_results]bool = undefined;
            for (c.hits[0..c.hit_len], 0..) |h, k| dis[k] = entries[h.index].disabled;
            _ = c.nav.move(.first, c.hit_len, dis[0..c.hit_len]);
        }
        pub fn results(c: *const Self) []const fuzzy.Hit {
            return c.hits[0..c.hit_len];
        }
        pub fn isEmpty(c: Self) bool {
            return c.hit_len == 0;
        }
        pub fn move(c: *Self, k: ListNav.Key, entries: []const Entry) void {
            var dis: [max_results]bool = undefined;
            for (c.hits[0..c.hit_len], 0..) |h, i| dis[i] = entries[h.index].disabled;
            _ = c.nav.move(k, c.hit_len, dis[0..c.hit_len]);
        }
        /// Enter: returns the entry index and records it as recent.
        pub fn accept(c: *Self) ?u32 {
            const h = c.nav.highlight orelse return null;
            const idx = c.hits[h].index;
            var k: usize = 0;
            while (k < c.recent_len and c.recent[k] != idx) k += 1;
            if (k == c.recent_len) {
                if (c.recent_len < c.recent.len) c.recent_len += 1;
                k = c.recent_len - 1;
            }
            std.mem.copyBackwards(u32, c.recent[1 .. k + 1], c.recent[0..k]);
            c.recent[0] = idx;
            return idx;
        }
        /// Group header is drawn before a hit whose group differs from the previous hit.
        pub fn startsGroup(c: *const Self, entries: []const Entry, i: usize) bool {
            if (i == 0) return true;
            return !std.mem.eql(u8, entries[c.hits[i].index].group, entries[c.hits[i - 1].index].group);
        }
    };
}

test "palette ranking, disabled skip, recents" {
    const entries = [_]Entry{
        .{ .label = "Open File", .group = "File", .shortcut = "Ctrl+O" },
        .{ .label = "Open Folder", .group = "File", .disabled = true },
        .{ .label = "Toggle Theme", .group = "View", .keywords = "dark light appearance" },
        .{ .label = "Settings", .group = "Preferences" },
    };
    var c = Command(8){};
    c.update(&entries);
    try std.testing.expectEqual(@as(usize, 4), c.results().len);
    _ = c.query.insert("dark");
    c.update(&entries);
    try std.testing.expectEqual(@as(u32, 2), c.results()[0].index);
    c.query.clear();
    _ = c.query.insert("open");
    c.update(&entries);
    c.move(.next, &entries); // skips disabled Open Folder, wraps
    try std.testing.expect(c.nav.highlight.? == 0);
    try std.testing.expectEqual(@as(?u32, 0), c.accept());
    c.query.clear();
    _ = c.query.insert("o");
    c.update(&entries);
    try std.testing.expectEqual(@as(u32, 0), c.results()[0].index);
    try std.testing.expect(c.startsGroup(&entries, 0));
}
