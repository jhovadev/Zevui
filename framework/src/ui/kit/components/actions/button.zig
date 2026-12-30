//! Button — primary action control. Variants: default, destructive, outline, secondary, ghost, link.
//! Sizes: sm, default, lg, icon, icon_sm. Supports loading (spinner + disabled) and icons.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Options = struct {
    variant: style.Variant = .default,
    size: style.Size = .default,
    disabled: bool = false,
    loading: bool = false,
    /// Icon glyph/name drawn by the adapter (e.g. a DVUI icon id). Optional.
    icon_leading: ?[]const u8 = null,
    icon_trailing: ?[]const u8 = null,
    full_width: bool = false,
    /// Accessible label when the button is icon-only.
    aria_label: ?[]const u8 = null,
};

/// Resolved visual + layout contract consumed by the DVUI adapter.
pub const Spec = struct {
    paint: style.Paint,
    height: f32,
    min_width: f32,
    pad_x: f32,
    gap: f32,
    radius: f32,
    interactive: bool,
    show_spinner: bool,
};

pub fn spec(t: *const Tokens, o: Options, s: style.Interaction) Spec {
    var st = s;
    st.disabled = s.disabled or o.disabled or o.loading;
    const h = style.height(t, o.size);
    const icon_only = o.size == .icon or o.size == .icon_sm;
    return .{
        .paint = style.control(t, o.variant, st),
        .height = h,
        .min_width = if (icon_only) h else h * 2,
        .pad_x = if (icon_only) 0 else if (o.size == .sm) t.metrics.pad_x * 0.75 else if (o.size == .lg) t.metrics.pad_x * 1.5 else t.metrics.pad_x,
        .gap = t.metrics.gap,
        .radius = t.radius.md,
        .interactive = !st.disabled,
        .show_spinner = o.loading,
    };
}

/// Click semantics: activation on release inside, or Enter/Space when focused.
pub const Press = struct {
    armed: bool = false,
    pub fn pointerDown(p: *Press, inside: bool, enabled: bool) void {
        p.armed = inside and enabled;
    }
    pub fn pointerUp(p: *Press, inside: bool) bool {
        defer p.armed = false;
        return p.armed and inside;
    }
    pub fn key(_: *Press, k: enum { enter, space, other }, enabled: bool) bool {
        return enabled and k != .other;
    }
};

pub fn validate(o: Options) error{IconButtonNeedsLabel}!void {
    if ((o.size == .icon or o.size == .icon_sm) and o.aria_label == null) return error.IconButtonNeedsLabel;
}

test "loading disables and shows spinner; release outside cancels" {
    const t = Tokens.resolve(.{});
    const s = spec(&t, .{ .loading = true }, .{});
    try std.testing.expect(!s.interactive and s.show_spinner);
    var p = Press{};
    p.pointerDown(true, true);
    try std.testing.expect(!p.pointerUp(false));
    p.pointerDown(true, true);
    try std.testing.expect(p.pointerUp(true));
    try std.testing.expectError(error.IconButtonNeedsLabel, validate(.{ .size = .icon }));
    try std.testing.expectEqual(s.height, spec(&t, .{ .size = .icon }, .{}).min_width);
}
