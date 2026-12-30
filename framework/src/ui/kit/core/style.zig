//! Variant × interaction-state → paint resolution. Shared by every component so hover,
//! focus, active and disabled behave identically across the kit.
const std = @import("std");
const Color = @import("color.zig").Color;
const tokens = @import("tokens.zig");
const Tokens = tokens.Tokens;

pub const Interaction = struct {
    hovered: bool = false,
    pressed: bool = false,
    focused: bool = false,
    disabled: bool = false,
    selected: bool = false,
    invalid: bool = false,
};

pub const Paint = struct {
    fill: Color,
    text: Color,
    border: ?Color = null,
    ring: ?Color = null,
    opacity: u8 = 255,
    underline: bool = false,
};

pub const Variant = enum { default, destructive, outline, secondary, ghost, link };
pub const Size = enum { sm, default, lg, icon, icon_sm };
pub const Tone = enum { neutral, info, success, warning, destructive };

const transparent = Color{ .r = 0, .g = 0, .b = 0, .a = 0 };

/// Button-like paint (Button, Toggle, ButtonGroup items, Pagination links, Menubar triggers…).
pub fn control(t: *const Tokens, v: Variant, s: Interaction) Paint {
    const c = &t.colors;
    const hover_k: f32 = if (s.pressed) 0.22 else if (s.hovered) 0.12 else 0;
    var p: Paint = switch (v) {
        .default => .{ .fill = c.primary.mix(c.background, hover_k), .text = c.primary_foreground },
        .destructive => .{ .fill = c.destructive.mix(c.background, hover_k), .text = c.destructive_foreground },
        .secondary => .{ .fill = c.secondary.mix(c.foreground, hover_k * 0.5), .text = c.secondary_foreground },
        .outline => .{ .fill = if (hover_k > 0 or s.selected) c.accent else c.background, .text = if (hover_k > 0) c.accent_foreground else c.foreground, .border = c.input },
        .ghost => .{ .fill = if (hover_k > 0 or s.selected) c.accent else transparent, .text = if (hover_k > 0 or s.selected) c.accent_foreground else c.foreground },
        .link => .{ .fill = transparent, .text = c.primary, .underline = s.hovered },
    };
    if (s.focused and !s.disabled) p.ring = c.ring;
    if (s.invalid) p.border = c.destructive;
    if (s.disabled) p.opacity = 128;
    return p;
}

/// Text field paint (Input, Textarea, InputOTP slot, Select trigger, Combobox…).
pub fn field(t: *const Tokens, s: Interaction) Paint {
    const c = &t.colors;
    return .{
        .fill = transparent,
        .text = c.foreground,
        .border = if (s.invalid) c.destructive else if (s.focused) c.ring else c.input,
        .ring = if (s.focused and !s.disabled) (if (s.invalid) c.destructive.withAlpha(90) else c.ring.withAlpha(90)) else null,
        .opacity = if (s.disabled) 128 else 255,
    };
}

/// Surface paint for elevated containers.
pub const Surface = enum { card, popover, muted, sidebar, overlay };
pub fn surface(t: *const Tokens, s: Surface) Paint {
    const c = &t.colors;
    return switch (s) {
        .card => .{ .fill = c.card, .text = c.card_foreground, .border = c.border },
        .popover => .{ .fill = c.popover, .text = c.popover_foreground, .border = c.border },
        .muted => .{ .fill = c.muted, .text = c.muted_foreground },
        .sidebar => .{ .fill = c.card.mix(c.background, 0.5), .text = c.foreground, .border = c.border },
        .overlay => .{ .fill = c.overlay, .text = c.foreground },
    };
}

/// Status tone paint (Alert, Badge, Toast, Test Results, Marker…).
pub fn tone(t: *const Tokens, k: Tone, solid: bool) Paint {
    const c = &t.colors;
    const base = switch (k) {
        .neutral => c.foreground,
        .info => c.info,
        .success => c.success,
        .warning => c.warning,
        .destructive => c.destructive,
    };
    if (solid) return .{ .fill = base, .text = if (base.contrastRatio(c.background) > base.contrastRatio(c.foreground)) c.background else c.foreground };
    return .{ .fill = base.withAlpha(28), .text = if (k == .neutral) c.foreground else base, .border = base.withAlpha(90) };
}

pub fn height(t: *const Tokens, s: Size) f32 {
    const m = &t.metrics;
    return switch (s) {
        .sm, .icon_sm => m.control_h_sm,
        .default, .icon => m.control_h,
        .lg => m.control_h_lg,
    };
}

test "disabled halves opacity, focus adds ring for every variant" {
    const t = Tokens.resolve(.{});
    for (@import("enums.zig").values(Variant)) |v| {
        try std.testing.expectEqual(@as(u8, 128), control(&t, v, .{ .disabled = true }).opacity);
        try std.testing.expect(control(&t, v, .{ .focused = true }).ring != null);
    }
    try std.testing.expect(field(&t, .{ .invalid = true }).border.?.eql(t.colors.destructive));
}
