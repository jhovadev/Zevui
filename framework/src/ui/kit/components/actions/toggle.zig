//! Toggle — two-state pressed button (e.g. Bold). Variants: default (ghost), outline.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Variant = enum { default, outline };
pub const Options = struct { variant: Variant = .default, size: style.Size = .default, disabled: bool = false };
pub const State = struct { pressed: bool = false };

pub fn activate(s: *State, o: Options) bool {
    if (o.disabled) return false;
    s.pressed = !s.pressed;
    return true;
}

pub fn paint(t: *const Tokens, o: Options, s: State, i: style.Interaction) style.Paint {
    var x = i;
    x.selected = s.pressed;
    x.disabled = i.disabled or o.disabled;
    return style.control(t, if (o.variant == .outline) .outline else .ghost, x);
}

test "toggle" {
    var s = State{};
    try std.testing.expect(activate(&s, .{}) and s.pressed);
    try std.testing.expect(!activate(&s, .{ .disabled = true }) and s.pressed);
    const t = Tokens.resolve(.{});
    try std.testing.expect(paint(&t, .{}, s, .{}).fill.eql(t.colors.accent));
}
