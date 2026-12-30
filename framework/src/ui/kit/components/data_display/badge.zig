//! Badge — small status label. Variants: default, secondary, destructive, outline + status tones.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Variant = enum { default, secondary, destructive, outline, success, warning, info };

pub fn paint(t: *const Tokens, v: Variant) style.Paint {
    const c = &t.colors;
    return switch (v) {
        .default => .{ .fill = c.primary, .text = c.primary_foreground },
        .secondary => .{ .fill = c.secondary, .text = c.secondary_foreground },
        .destructive => .{ .fill = c.destructive, .text = c.destructive_foreground },
        .outline => .{ .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .text = c.foreground, .border = c.border },
        .success => style.tone(t, .success, false),
        .warning => style.tone(t, .warning, false),
        .info => style.tone(t, .info, false),
    };
}
/// Count label with cap: 5 → "5", 120 (max 99) → "99+".
pub fn countLabel(n: u32, max: u32, buf: []u8) []const u8 {
    if (n > max) return std.fmt.bufPrint(buf, "{d}+", .{max}) catch "";
    return std.fmt.bufPrint(buf, "{d}", .{n}) catch "";
}
pub fn height(t: *const Tokens) f32 {
    return t.type.small.line_height + 4;
}

test "badge count and paints" {
    var b: [8]u8 = undefined;
    try std.testing.expectEqualStrings("99+", countLabel(120, 99, &b));
    const t = Tokens.resolve(.{ .theme = .light });
    try std.testing.expect(paint(&t, .outline).border != null);
}
