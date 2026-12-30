//! Bridge from Zevui's existing Appearance (Graphite/Light/Contrast, Lavanda..Ambar, Compact/Comfortable) to kit Tokens.
//! Pure Zig: depends on the existing `tokens.zig` design tokens, never on DVUI. One source of truth for appearance.
const std = @import("std");
const zt = @import("../../tokens.zig");
const kt = @import("tokens.zig");
const Color = @import("color.zig").Color;

fn conv(c: zt.Color) Color {
    return .{ .r = c.r, .g = c.g, .b = c.b };
}

/// Resolve the shadcn-style semantic tokens for a Zevui appearance. Allocation-free;
/// call when the appearance changes and keep the result (it is ~1 KB of plain data).
pub fn tokensFor(a: zt.Appearance) kt.Tokens {
    const theme: kt.ThemeName = switch (a.mode) {
        .graphite => .graphite,
        .light => .light,
        .contrast => .contrast,
    };
    const density: kt.Density = switch (a.density) {
        .compact => .compact,
        .comfortable => .comfortable,
    };
    var t = kt.Tokens.resolve(.{ .theme = theme, .density = density, .accent = .neutral });
    // Light mode uses the darker accent ink so primary text/fills stay legible on white.
    const brand = if (a.mode == .light) zt.accentInk(a.accent) else zt.accentColor(a.mode, a.accent);
    kt.applyCustomAccent(&t.colors, theme, conv(brand));
    // Keep the existing Zevui surfaces so kit widgets sit seamlessly in current apps.
    const p = zt.palette(a);
    t.colors.background = conv(p.canvas);
    t.colors.card = conv(p.surface);
    t.colors.popover = conv(p.elevated);
    t.colors.border = conv(p.border);
    t.colors.input = conv(p.border);
    t.colors.foreground = conv(p.text);
    t.colors.card_foreground = conv(p.text);
    t.colors.popover_foreground = conv(p.text);
    t.colors.muted_foreground = conv(p.muted);
    return t;
}

test "every Zevui appearance maps to legible kit tokens and accents only touch primary/ring" {
    inline for (.{ zt.Mode.graphite, zt.Mode.light, zt.Mode.contrast }) |mode| {
        inline for (.{ zt.Accent.lavender, zt.Accent.coral, zt.Accent.mint, zt.Accent.sky, zt.Accent.amber }) |accent| {
            inline for (.{ zt.Density.compact, zt.Density.comfortable }) |density| {
                const t = tokensFor(.{ .mode = mode, .accent = accent, .density = density });
                try std.testing.expect(t.colors.foreground.contrastRatio(t.colors.background) >= 4.5);
                try std.testing.expect(t.colors.primary_foreground.contrastRatio(t.colors.primary) >= 3.0);
            }
        }
    }
    const a = tokensFor(.{ .accent = .lavender });
    const b = tokensFor(.{ .accent = .amber });
    try std.testing.expect(a.colors.success.eql(b.colors.success));
    try std.testing.expect(!a.colors.ring.eql(b.colors.ring));
    try std.testing.expectEqual(@as(f32, 28), tokensFor(.{ .density = .compact }).metrics.control_h);
}
