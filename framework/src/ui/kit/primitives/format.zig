//! Small, allocation-free formatters shared by components.
const std = @import("std");

/// 1536 → "1.5 KB"
pub fn bytes(n: u64, buf: []u8) []const u8 {
    const units = [_][]const u8{ "B", "KB", "MB", "GB", "TB" };
    var v: f64 = @floatFromInt(n);
    var u: usize = 0;
    while (v >= 1024 and u + 1 < units.len) : (u += 1) v /= 1024;
    if (u == 0) return std.fmt.bufPrint(buf, "{d} B", .{n}) catch "";
    return std.fmt.bufPrint(buf, "{d:.1} {s}", .{ v, units[u] }) catch "";
}

/// 1234567 → "1.2M", 12345 → "12.3K"
pub fn compact(n: u64, buf: []u8) []const u8 {
    const f: f64 = @floatFromInt(n);
    if (n >= 1_000_000) return std.fmt.bufPrint(buf, "{d:.1}M", .{f / 1_000_000}) catch "";
    if (n >= 1_000) return std.fmt.bufPrint(buf, "{d:.1}K", .{f / 1_000}) catch "";
    return std.fmt.bufPrint(buf, "{d}", .{n}) catch "";
}

/// 65_400 ms → "1m 5s", 900 → "900ms"
pub fn duration(ms: u64, buf: []u8) []const u8 {
    if (ms < 1000) return std.fmt.bufPrint(buf, "{d}ms", .{ms}) catch "";
    const s = ms / 1000;
    if (s < 60) return std.fmt.bufPrint(buf, "{d}.{d}s", .{ s, (ms % 1000) / 100 }) catch "";
    return std.fmt.bufPrint(buf, "{d}m {d}s", .{ s / 60, s % 60 }) catch "";
}

/// Up to two initials from a display name: "Ada Lovelace" → "AL".
pub fn initials(name: []const u8, buf: *[8]u8) []const u8 {
    var n: usize = 0;
    var it = std.mem.tokenizeAny(u8, name, " \t-_.");
    var last: ?[]const u8 = null;
    if (it.next()) |w| n = appendFirst(buf, n, w);
    while (it.next()) |w| last = w;
    if (last) |w| n = appendFirst(buf, n, w);
    return buf[0..n];
}
fn appendFirst(buf: *[8]u8, n: usize, w: []const u8) usize {
    const len = std.unicode.utf8ByteSequenceLength(w[0]) catch 1;
    const l = @min(len, w.len);
    if (n + l > buf.len) return n;
    @memcpy(buf[n .. n + l], w[0..l]);
    if (l == 1) buf[n] = std.ascii.toUpper(buf[n]);
    // Latin-1 supplement lowercase (à..þ except ÷) → uppercase: covers á é í ó ú ñ ü ç.
    if (l == 2 and buf[n] == 0xC3 and buf[n + 1] >= 0xA0 and buf[n + 1] <= 0xBE and buf[n + 1] != 0xB7) buf[n + 1] -= 0x20;
    return n + l;
}

test "formatters" {
    var b: [32]u8 = undefined;
    try std.testing.expectEqualStrings("1.5 KB", bytes(1536, &b));
    try std.testing.expectEqualStrings("12 B", bytes(12, &b));
    try std.testing.expectEqualStrings("1.2M", compact(1_234_567, &b));
    try std.testing.expectEqualStrings("1m 5s", duration(65_400, &b));
    try std.testing.expectEqualStrings("2.5s", duration(2_500, &b));
    var ib: [8]u8 = undefined;
    try std.testing.expectEqualStrings("AL", initials("ada  lovelace", &ib));
    try std.testing.expectEqualStrings("Ñ", initials("ñandú", &ib));
}
