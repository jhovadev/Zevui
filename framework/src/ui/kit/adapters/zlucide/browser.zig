//! Opt-in icon browser model. This is the ONLY kit file that references ZLucide's full
//! catalog/lookup tables; import it only from galleries and pickers.
const std = @import("std");
const lucide = @import("zlucide");

pub const Entry = struct { index: u32, id: []const u8, zig_name: []const u8, alias: bool };

pub const total: usize = lucide.catalog.all.len;

/// Case-insensitive search over ids and tags. Deprecated aliases are skipped unless asked.
pub fn search(query: []const u8, include_aliases: bool, out: []u32) []u32 {
    var n: usize = 0;
    for (&lucide.catalog.all, 0..) |*ic, i| {
        if (n == out.len) break;
        if (!include_aliases and ic.alias_of != null) continue;
        if (!lucide.catalog.matches(ic, query)) continue;
        out[n] = @intCast(i);
        n += 1;
    }
    return out[0..n];
}

pub fn entry(index: u32) Entry {
    const ic = &lucide.catalog.all[index];
    return .{ .index = index, .id = ic.id, .zig_name = ic.zig_name, .alias = ic.alias_of != null };
}

pub fn bytes(index: u32) ?[]const u8 {
    return lucide.lookup.byName(lucide.catalog.all[index].id);
}

/// Identifier copied to the clipboard: `lucide.icons.<zig_name>` ready to paste in Zig.
pub fn copyText(index: u32, buf: []u8) []const u8 {
    return std.fmt.bufPrint(buf, "lucide.icons.{s}", .{lucide.catalog.all[index].zig_name}) catch buf[0..0];
}

/// Grid paging helper for a virtualized browser: rows of `cols` cells.
pub fn rowCount(matches: usize, cols: usize) usize {
    if (cols == 0) return 0;
    return (matches + cols - 1) / cols;
}

test "browser searches the full catalog and resolves bytes for every hit" {
    var buf: [4096]u32 = undefined;
    const all = search("", false, &buf);
    try std.testing.expect(all.len > 2000);
    const arrows = search("arrow", false, &buf);
    try std.testing.expect(arrows.len > 20);
    for (arrows) |i| try std.testing.expect(bytes(i) != null);
    var cb: [96]u8 = undefined;
    const idx = search("chevron-down", false, &buf)[0];
    try std.testing.expectEqualStrings("lucide.icons.chevron_down", copyText(idx, &cb));
    try std.testing.expectEqual(@as(usize, 3), rowCount(17, 8));
}
