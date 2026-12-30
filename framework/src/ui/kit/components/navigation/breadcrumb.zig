//! Breadcrumb — path trail; collapses middle items into an ellipsis menu when too many.
const std = @import("std");

pub const Crumb = struct { label: []const u8, current: bool = false };
pub const Shown = union(enum) { crumb: usize, ellipsis: struct { from: usize, to: usize } };

/// Keeps first `head` and last `tail` crumbs; collapsed range is exposed for a dropdown.
pub fn collapse(count: usize, max_visible: usize, head: usize, out: []Shown) []Shown {
    var n: usize = 0;
    if (count <= max_visible or max_visible < head + 2) {
        for (0..count) |i| if (n < out.len) {
            out[n] = .{ .crumb = i };
            n += 1;
        };
        return out[0..n];
    }
    const tail = max_visible - head - 1;
    for (0..head) |i| {
        out[n] = .{ .crumb = i };
        n += 1;
    }
    out[n] = .{ .ellipsis = .{ .from = head, .to = count - tail } };
    n += 1;
    for ((count - tail)..count) |i| {
        out[n] = .{ .crumb = i };
        n += 1;
    }
    return out[0..n];
}

/// Splits a filesystem/URL path into crumbs ("C:\\a\\b" or "/a/b/").
pub fn fromPath(path: []const u8, out: [][]const u8) [][]const u8 {
    var n: usize = 0;
    var it = std.mem.tokenizeAny(u8, path, "/\\");
    while (it.next()) |seg| if (n < out.len) {
        out[n] = seg;
        n += 1;
    };
    return out[0..n];
}

test "collapse and path" {
    var b: [8]Shown = undefined;
    const s = collapse(7, 4, 1, &b);
    try std.testing.expectEqual(@as(usize, 4), s.len);
    try std.testing.expectEqual(@as(usize, 1), s[1].ellipsis.from);
    try std.testing.expectEqual(@as(usize, 5), s[1].ellipsis.to);
    try std.testing.expectEqual(@as(usize, 6), s[3].crumb);
    var pb: [8][]const u8 = undefined;
    try std.testing.expectEqual(@as(usize, 3), fromPath("C:\\Users\\dev\\", &pb).len);
}
