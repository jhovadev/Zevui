//! Keyboard highlight navigation for lists/menus/radio groups/tabs, skipping disabled items,
//! with typeahead. Allocation-free.
const std = @import("std");

pub const Key = enum { next, prev, first, last, page_next, page_prev };

pub const Navigator = struct {
    highlight: ?usize = null,
    wrap: bool = true,
    page: usize = 8,
    ta_buf: [32]u8 = undefined,
    ta_len: usize = 0,
    ta_last_ms: u64 = 0,

    fn enabled(disabled: ?[]const bool, i: usize) bool {
        const d = disabled orelse return true;
        return i >= d.len or !d[i];
    }

    pub fn clampTo(n: *Navigator, count: usize) void {
        if (n.highlight) |h| if (h >= count) {
            n.highlight = if (count == 0) null else count - 1;
        };
    }

    /// Returns the new highlight (or null if nothing is enabled).
    pub fn move(n: *Navigator, key: Key, count: usize, disabled: ?[]const bool) ?usize {
        if (count == 0) {
            n.highlight = null;
            return null;
        }
        const start: usize = switch (key) {
            .first => 0,
            .last => count - 1,
            else => n.highlight orelse (if (key == .prev or key == .page_prev) count - 1 else 0),
        };
        const fwd = switch (key) {
            .next, .page_next, .first => true,
            else => false,
        };
        var i = start;
        const fresh = n.highlight == null or key == .first or key == .last;
        var steps: usize = switch (key) {
            .page_next, .page_prev => n.page,
            else => if (fresh) 0 else 1,
        };
        // step `steps` enabled items, then ensure landing on an enabled one
        var guard: usize = 0;
        while (guard < count * 2) : (guard += 1) {
            if (steps == 0 and enabled(disabled, i)) break;
            const nxt = step(i, fwd, count, n.wrap and key != .page_next and key != .page_prev) orelse break;
            i = nxt;
            if (steps > 0 and enabled(disabled, i)) steps -= 1;
        }
        if (!enabled(disabled, i)) return n.highlight;
        n.highlight = i;
        return i;
    }

    fn step(i: usize, fwd: bool, count: usize, wrap: bool) ?usize {
        if (fwd) {
            if (i + 1 < count) return i + 1;
            return if (wrap) 0 else null;
        }
        if (i > 0) return i - 1;
        return if (wrap) count - 1 else null;
    }

    /// Typeahead: characters typed within 700 ms accumulate into a prefix.
    pub fn typeahead(n: *Navigator, ch: u8, now_ms: u64, labels: []const []const u8, disabled: ?[]const bool) ?usize {
        if (now_ms -| n.ta_last_ms > 700) n.ta_len = 0;
        n.ta_last_ms = now_ms;
        if (n.ta_len < n.ta_buf.len) {
            n.ta_buf[n.ta_len] = std.ascii.toLower(ch);
            n.ta_len += 1;
        }
        const prefix = n.ta_buf[0..n.ta_len];
        const start = if (n.highlight) |h| (if (n.ta_len == 1) h + 1 else h) else 0;
        var k: usize = 0;
        while (k < labels.len) : (k += 1) {
            const i = (start + k) % labels.len;
            if (enabled(disabled, i) and std.ascii.startsWithIgnoreCase(labels[i], prefix)) {
                n.highlight = i;
                return i;
            }
        }
        return null;
    }
};

test "navigation skips disabled and wraps" {
    var n = Navigator{};
    const dis = [_]bool{ false, true, false, false };
    try std.testing.expectEqual(@as(?usize, 0), n.move(.next, 4, &dis));
    try std.testing.expectEqual(@as(?usize, 2), n.move(.next, 4, &dis));
    try std.testing.expectEqual(@as(?usize, 3), n.move(.next, 4, &dis));
    try std.testing.expectEqual(@as(?usize, 0), n.move(.next, 4, &dis));
    try std.testing.expectEqual(@as(?usize, 3), n.move(.prev, 4, &dis));
    try std.testing.expectEqual(@as(?usize, 3), n.move(.last, 4, &dis));
    const all = [_]bool{ true, true };
    var m = Navigator{};
    try std.testing.expectEqual(@as(?usize, null), m.move(.next, 2, &all));
}

test "typeahead" {
    var n = Navigator{};
    const labels = [_][]const u8{ "Apple", "Banana", "Blueberry", "Cherry" };
    try std.testing.expectEqual(@as(?usize, 1), n.typeahead('b', 1000, &labels, null));
    try std.testing.expectEqual(@as(?usize, 2), n.typeahead('l', 1100, &labels, null));
    try std.testing.expectEqual(@as(?usize, 3), n.typeahead('c', 5000, &labels, null));
}
