//! Label — text bound to a control id; required marker; disabled peer dimming; click focuses target.
const std = @import("std");
const Tokens = @import("../../core/tokens.zig").Tokens;
const Color = @import("../../core/color.zig").Color;

pub const Options = struct { text: []const u8, for_id: u32 = 0, required: bool = false, disabled: bool = false, optional_hint: bool = false };

pub fn color(t: *const Tokens, o: Options) Color {
    return if (o.disabled) t.colors.foreground.withAlpha(128) else t.colors.foreground;
}
pub fn requiredColor(t: *const Tokens) Color {
    return t.colors.destructive;
}
/// Writes the visible label with markers: "Email *" or "Phone (optional)".
pub fn render(o: Options, buf: []u8) []const u8 {
    const suffix: []const u8 = if (o.required) " *" else if (o.optional_hint) " (optional)" else "";
    return std.fmt.bufPrint(buf, "{s}{s}", .{ o.text, suffix }) catch o.text;
}
/// Clicking a label focuses its control (adapter calls focus(for_id)).
pub fn clickTarget(o: Options) ?u32 {
    return if (o.disabled or o.for_id == 0) null else o.for_id;
}

test "label" {
    var b: [32]u8 = undefined;
    try std.testing.expectEqualStrings("Email *", render(.{ .text = "Email", .required = true }, &b));
    try std.testing.expectEqual(@as(?u32, null), clickTarget(.{ .text = "x", .for_id = 3, .disabled = true }));
}
