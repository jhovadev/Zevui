//! Card — surface with optional header (title/description/action), content and footer.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;
const g = @import("../../core/geometry.zig");

pub const Options = struct {
    has_header: bool = true,
    has_footer: bool = false,
    has_action: bool = false,
    /// Interactive cards (selectable tiles) get hover/focus paint.
    interactive: bool = false,
    selected: bool = false,
};

pub const Layout = struct {
    paint: style.Paint,
    padding: g.Insets,
    section_gap: f32,
    radius: f32,
    elevation: u2,
};

pub fn layout(t: *const Tokens, o: Options, i: style.Interaction) Layout {
    var p = style.surface(t, .card);
    if (o.interactive and (i.hovered or o.selected)) p.border = if (o.selected) t.colors.ring else t.colors.input;
    if (o.interactive and i.focused) p.ring = t.colors.ring;
    const pad = if (t.appearance.density == .compact) t.spacing.at(4) else t.spacing.at(6);
    return .{ .paint = p, .padding = g.Insets.all(pad), .section_gap = pad, .radius = t.radius.xl, .elevation = 1 };
}

test "selected interactive card uses ring border" {
    const t = Tokens.resolve(.{});
    const l = layout(&t, .{ .interactive = true, .selected = true }, .{});
    try std.testing.expect(l.paint.border.?.eql(t.colors.ring));
    try std.testing.expect(layout(&t, .{}, .{}).paint.border.?.eql(t.colors.border));
}
