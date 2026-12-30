//! Alert — inline callout with tone (default/info/success/warning/destructive), icon slot,
//! title, description, optional action and dismiss.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Variant = enum { default, info, success, warning, destructive };
pub const Options = struct { variant: Variant = .default, dismissible: bool = false, has_action: bool = false };

pub fn paint(t: *const Tokens, v: Variant) style.Paint {
    return switch (v) {
        .default => .{ .fill = t.colors.card, .text = t.colors.card_foreground, .border = t.colors.border },
        .info => style.tone(t, .info, false),
        .success => style.tone(t, .success, false),
        .warning => style.tone(t, .warning, false),
        .destructive => .{ .fill = t.colors.card, .text = t.colors.destructive, .border = t.colors.destructive.withAlpha(110) },
    };
}
pub fn icon(v: Variant) []const u8 {
    return switch (v) {
        .default, .info => "info",
        .success => "circle-check",
        .warning => "triangle-alert",
        .destructive => "circle-alert",
    };
}
/// Destructive/warning alerts are announced assertively by assistive tech adapters.
pub fn assertive(v: Variant) bool {
    return v == .destructive or v == .warning;
}
pub const State = struct {
    dismissed: bool = false,
    pub fn dismiss(s: *State, o: Options) void {
        if (o.dismissible) s.dismissed = true;
    }
};

test "alert" {
    const t = Tokens.resolve(.{});
    try std.testing.expect(paint(&t, .destructive).text.eql(t.colors.destructive));
    var s = State{};
    s.dismiss(.{});
    try std.testing.expect(!s.dismissed);
    try std.testing.expect(assertive(.warning));
}
