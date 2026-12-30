//! Sources — collapsible "Used N sources" list with favicon-host labels and dedupe.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;
const citation = @import("inline_citation.zig");

pub const State = struct { d: Disclosure = .{} };

pub fn header(n: usize, buf: []u8) []const u8 {
    return std.fmt.bufPrint(buf, "Used {d} source{s}", .{ n, if (n == 1) "" else "s" }) catch "";
}
/// Writes indices of unique URLs (first occurrence wins).
pub fn unique(sources: []const citation.Source, out: []u32) []u32 {
    var n: usize = 0;
    outer: for (sources, 0..) |s, i| {
        for (out[0..n]) |j| if (std.mem.eql(u8, sources[j].url, s.url)) continue :outer;
        if (n == out.len) break;
        out[n] = @intCast(i);
        n += 1;
    }
    return out[0..n];
}

test "sources" {
    const s = [_]citation.Source{ .{ .title = "a", .url = "https://x.dev" }, .{ .title = "b", .url = "https://x.dev" }, .{ .title = "c", .url = "https://y.dev" } };
    var b: [8]u32 = undefined;
    try std.testing.expectEqual(@as(usize, 2), unique(&s, &b).len);
    var hb: [32]u8 = undefined;
    try std.testing.expectEqualStrings("Used 1 source", header(1, &hb));
}
