//! Pagination — page state + compact page list with ellipses ("1 … 4 5 6 … 20").
const std = @import("std");

pub const State = struct {
    page: usize = 0, // 0-based
    page_size: usize = 10,
    total: usize = 0,

    pub fn pages(s: State) usize {
        if (s.page_size == 0) return 1;
        return @max(1, (s.total + s.page_size - 1) / s.page_size);
    }
    pub fn clamp(s: *State) void {
        s.page = @min(s.page, s.pages() - 1);
    }
    pub fn range(s: State) [2]usize {
        const a = @min(s.total, s.page * s.page_size);
        return .{ a, @min(s.total, a + s.page_size) };
    }
    pub fn next(s: *State) void {
        if (s.page + 1 < s.pages()) s.page += 1;
    }
    pub fn prev(s: *State) void {
        s.page -|= 1;
    }
    pub fn hasNext(s: State) bool {
        return s.page + 1 < s.pages();
    }
    pub fn hasPrev(s: State) bool {
        return s.page > 0;
    }
    /// Changing page size keeps the first visible row on screen.
    pub fn setPageSize(s: *State, n: usize) void {
        const first = s.range()[0];
        s.page_size = @max(1, n);
        s.page = first / s.page_size;
        s.clamp();
    }
};

pub const Item = union(enum) { page: usize, ellipsis };

/// `siblings` pages around current; always first & last. Output length is ≤ 2*siblings+5.
pub fn items(current: usize, pages: usize, siblings: usize, out: []Item) []Item {
    var n: usize = 0;
    const push = struct {
        fn f(o: []Item, k: *usize, it: Item) void {
            if (k.* < o.len) {
                o[k.*] = it;
                k.* += 1;
            }
        }
    }.f;
    const window = 2 * siblings + 5;
    if (pages <= window) {
        for (0..pages) |p| push(out, &n, .{ .page = p });
        return out[0..n];
    }
    const left = @max(current -| siblings, 1);
    const right = @min(current + siblings, pages - 2);
    const show_left_dots = left > 2;
    const show_right_dots = right < pages - 3;
    push(out, &n, .{ .page = 0 });
    if (!show_left_dots) {
        for (1..(3 + 2 * siblings)) |p| push(out, &n, .{ .page = p });
        push(out, &n, .ellipsis);
    } else if (!show_right_dots) {
        push(out, &n, .ellipsis);
        for ((pages - 3 - 2 * siblings)..(pages - 1)) |p| push(out, &n, .{ .page = p });
    } else {
        push(out, &n, .ellipsis);
        for (left..right + 1) |p| push(out, &n, .{ .page = p });
        push(out, &n, .ellipsis);
    }
    push(out, &n, .{ .page = pages - 1 });
    return out[0..n];
}

test "page list shapes" {
    var b: [16]Item = undefined;
    const mid = items(9, 20, 1, &b);
    try std.testing.expectEqual(@as(usize, 7), mid.len);
    try std.testing.expect(mid[1] == .ellipsis and mid[5] == .ellipsis);
    try std.testing.expectEqual(@as(usize, 8), mid[2].page);
    const start = items(0, 20, 1, &b);
    try std.testing.expect(start[5] == .ellipsis and start[6].page == 19);
    try std.testing.expectEqual(@as(usize, 7), start.len);
    const end = items(19, 20, 1, &b);
    try std.testing.expect(end[1] == .ellipsis and end[2].page == 15);
    try std.testing.expectEqual(@as(usize, 3), items(1, 3, 1, &b).len);
}

test "state" {
    var s = State{ .total = 95, .page_size = 10, .page = 9 };
    try std.testing.expectEqual([2]usize{ 90, 95 }, s.range());
    s.setPageSize(25);
    try std.testing.expectEqual(@as(usize, 3), s.page);
    s.next();
    try std.testing.expectEqual(@as(usize, 3), s.page);
}
