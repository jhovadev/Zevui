//! Inline Citation — numbered citation pill inside text; hover card with a pager over the
//! sources backing the claim. Composition: Hover Card + Carousel-like index + Badge.
const std = @import("std");
const HoverIntent = @import("../../primitives/hover_intent.zig").HoverIntent;

pub const Source = struct { title: []const u8, url: []const u8, snippet: []const u8 = "" };

/// Hostname shown in the pill: "https://ui.shadcn.com/docs" → "ui.shadcn.com".
pub fn host(url: []const u8) []const u8 {
    var u = url;
    if (std.mem.indexOf(u8, u, "://")) |i| u = u[i + 3 ..];
    if (std.mem.indexOfAny(u8, u, "/?#")) |i| u = u[0..i];
    if (std.mem.startsWith(u8, u, "www.")) u = u[4..];
    return u;
}

pub const State = struct {
    intent: HoverIntent = .{ .open_delay_ms = 300, .close_delay_ms = 200 },
    page: usize = 0,
    pub fn next(s: *State, n: usize) void {
        if (n > 0) s.page = (s.page + 1) % n;
    }
    pub fn prev(s: *State, n: usize) void {
        if (n > 0) s.page = (s.page + n - 1) % n;
    }
};

/// Pill text: "ui.shadcn.com +2"
pub fn pill(sources: []const Source, buf: []u8) []const u8 {
    if (sources.len == 0) return "";
    if (sources.len == 1) return host(sources[0].url);
    return std.fmt.bufPrint(buf, "{s} +{d}", .{ host(sources[0].url), sources.len - 1 }) catch "";
}

test "citation pill and paging" {
    const src = [_]Source{ .{ .title = "Docs", .url = "https://www.ui.shadcn.com/docs?x=1" }, .{ .title = "GH", .url = "https://github.com" } };
    var b: [64]u8 = undefined;
    try std.testing.expectEqualStrings("ui.shadcn.com +1", pill(&src, &b));
    var s = State{};
    s.prev(2);
    try std.testing.expectEqual(@as(usize, 1), s.page);
}
