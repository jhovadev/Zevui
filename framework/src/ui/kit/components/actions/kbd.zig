//! Kbd — keyboard shortcut display. Parses "Ctrl+Shift+K" into keys and renders per platform.
const std = @import("std");

pub const Platform = enum { windows, linux, macos };
pub const Mods = packed struct { ctrl: bool = false, shift: bool = false, alt: bool = false, meta: bool = false };
pub const Shortcut = struct { mods: Mods = .{}, key: []const u8 = "" };

pub fn parse(s: []const u8) ?Shortcut {
    var out = Shortcut{};
    var it = std.mem.tokenizeScalar(u8, s, '+');
    while (it.next()) |raw| {
        const p = std.mem.trim(u8, raw, " ");
        if (std.ascii.eqlIgnoreCase(p, "ctrl") or std.ascii.eqlIgnoreCase(p, "control")) out.mods.ctrl = true else if (std.ascii.eqlIgnoreCase(p, "shift")) out.mods.shift = true else if (std.ascii.eqlIgnoreCase(p, "alt") or std.ascii.eqlIgnoreCase(p, "option")) out.mods.alt = true else if (std.ascii.eqlIgnoreCase(p, "cmd") or std.ascii.eqlIgnoreCase(p, "meta") or std.ascii.eqlIgnoreCase(p, "win") or std.ascii.eqlIgnoreCase(p, "mod")) out.mods.meta = true else {
            if (out.key.len != 0) return null; // two non-modifier keys
            out.key = p;
        }
    }
    return if (out.key.len == 0) null else out;
}

/// Renders into `buf` using platform conventions: "⌘⇧K" on macOS, "Ctrl+Shift+K" elsewhere.
pub fn format(sc: Shortcut, p: Platform, buf: []u8) []const u8 {
    var w: usize = 0;
    const mac = p == .macos;
    const parts = [_]struct { on: bool, mac: []const u8, other: []const u8 }{
        .{ .on = sc.mods.ctrl, .mac = "Ctrl+", .other = "Ctrl+" },
        .{ .on = sc.mods.alt, .mac = "Opt+", .other = "Alt+" },
        .{ .on = sc.mods.shift, .mac = "Shift+", .other = "Shift+" },
        .{ .on = sc.mods.meta, .mac = "Cmd+", .other = if (p == .windows) "Win+" else "Super+" },
    };
    for (parts) |x| if (x.on) {
        const s = if (mac) x.mac else x.other;
        if (w + s.len > buf.len) return buf[0..w];
        @memcpy(buf[w .. w + s.len], s);
        w += s.len;
    };
    const n = @min(sc.key.len, buf.len - w);
    for (sc.key[0..n], 0..) |c, i| buf[w + i] = if (sc.key.len == 1) std.ascii.toUpper(c) else c;
    return buf[0 .. w + n];
}

pub fn matches(sc: Shortcut, mods: Mods, key: []const u8) bool {
    return @as(u4, @bitCast(sc.mods)) == @as(u4, @bitCast(mods)) and std.ascii.eqlIgnoreCase(sc.key, key);
}

test "parse and format" {
    const sc = parse("ctrl + shift + k").?;
    var b: [32]u8 = undefined;
    try std.testing.expectEqualStrings("Ctrl+Shift+K", format(sc, .windows, &b));
    try std.testing.expectEqualStrings("Ctrl+Shift+K", format(sc, .macos, &b));
    try std.testing.expect(parse("Ctrl+A+B") == null);
    try std.testing.expect(matches(sc, .{ .ctrl = true, .shift = true }, "K"));
}
