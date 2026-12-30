//! Semantic design tokens (shadcn/ui naming) + Zevui appearance (theme, accent, density).
//! Single source of truth: components never hardcode colors; they resolve from `Tokens`.
const std = @import("std");
const Color = @import("color.zig").Color;
const icon_port = @import("icon.zig");

pub const ThemeName = enum {
    graphite,
    light,
    contrast,
    mowa_obsidian,
    mowa_slate,
    mowa_paper,
    mowa_terminal,

    /// Light surfaces need darker accent inks and the light DVUI base theme.
    pub fn isLight(t: ThemeName) bool {
        return t == .light or t == .mowa_paper;
    }
    pub fn label(t: ThemeName) []const u8 {
        return switch (t) {
            .graphite => "Graphite",
            .light => "Light",
            .contrast => "Contrast",
            .mowa_obsidian => "MOWA Obsidian",
            .mowa_slate => "MOWA Slate",
            .mowa_paper => "MOWA Paper",
            .mowa_terminal => "MOWA Terminal",
        };
    }
};
pub const Accent = enum { neutral, blue, violet, green, orange, rose };
pub const Density = enum { compact, comfortable };

pub const SemanticColors = struct {
    background: Color,
    foreground: Color,
    card: Color,
    card_foreground: Color,
    popover: Color,
    popover_foreground: Color,
    primary: Color,
    primary_foreground: Color,
    secondary: Color,
    secondary_foreground: Color,
    muted: Color,
    muted_foreground: Color,
    accent: Color,
    accent_foreground: Color,
    destructive: Color,
    destructive_foreground: Color,
    border: Color,
    input: Color,
    ring: Color,
    chart: [5]Color,
    success: Color,
    warning: Color,
    @"error": Color,
    info: Color,
    overlay: Color,
};

pub const Spacing = struct {
    // 4px base scale: 0,1,2,3,4,5,6,8,10,12,16 → index into `scale`.
    pub const scale_default: [11]f32 = .{ 0, 4, 8, 12, 16, 20, 24, 32, 40, 48, 64 };
    scale: [11]f32 = scale_default,
    pub fn at(s: Spacing, step: usize) f32 {
        return s.scale[@min(step, s.scale.len - 1)];
    }
};

pub const Radius = struct { sm: f32, md: f32, lg: f32, xl: f32, full: f32 = 9999 };

pub const FontWeight = enum(u16) { regular = 400, medium = 500, semibold = 600, bold = 700 };
pub const TextStyle = struct { size: f32, line_height: f32, weight: FontWeight = .regular, mono: bool = false };

pub const Typography = struct {
    h1: TextStyle,
    h2: TextStyle,
    h3: TextStyle,
    h4: TextStyle,
    lead: TextStyle,
    body: TextStyle,
    small: TextStyle,
    muted: TextStyle,
    code: TextStyle,
    kbd: TextStyle,
};

/// Dimensions derived from density. All components size from here.
pub const Metrics = struct {
    control_h: f32,
    control_h_sm: f32,
    control_h_lg: f32,
    pad_x: f32,
    pad_y: f32,
    gap: f32,
    icon: f32,
    icon_sm: f32,
    border_w: f32 = 1,
    ring_w: f32 = 2,
    ring_offset: f32 = 2,
    row_h: f32,
    menu_item_h: f32,
    switch_w: f32,
    switch_h: f32,
    checkbox: f32,
    slider_track: f32 = 4,
    slider_thumb: f32,
};

pub const Elevation = struct {
    /// Shadow alpha per level (0 = flat, 1 = card, 2 = popover, 3 = dialog).
    shadow_alpha: [4]u8 = .{ 0, 20, 40, 64 },
    shadow_blur: [4]f32 = .{ 0, 2, 8, 24 },
};

pub const Motion = struct {
    fast_ms: u32 = 120,
    base_ms: u32 = 180,
    slow_ms: u32 = 280,
    tooltip_delay_ms: u32 = 500,
    hover_card_open_ms: u32 = 600,
    hover_card_close_ms: u32 = 250,
    reduced_motion: bool = false,
};

pub const Appearance = struct {
    theme: ThemeName = .graphite,
    accent: Accent = .neutral,
    density: Density = .compact,
};

pub const Tokens = struct {
    appearance: Appearance,
    colors: SemanticColors,
    spacing: Spacing = .{},
    radius: Radius,
    type: Typography,
    metrics: Metrics,
    elevation: Elevation = .{},
    motion: Motion = .{},
    /// Icon port injected by the composition root (ZLucide adapter or text fallback).
    icons: icon_port.Provider = icon_port.Provider.none,

    /// Pure, allocation-free. Call once when appearance changes and keep the result.
    pub fn resolve(a: Appearance) Tokens {
        var c = baseColors(a.theme);
        applyAccent(&c, a.theme, a.accent);
        return .{
            .appearance = a,
            .colors = c,
            .radius = switch (a.theme) {
                .contrast => .{ .sm = 2, .md = 4, .lg = 6, .xl = 8 },
                // MOWA: tighter, crisper corners for a dense desktop feel.
                .mowa_obsidian, .mowa_slate, .mowa_paper, .mowa_terminal => .{ .sm = 3, .md = 5, .lg = 7, .xl = 10 },
                else => .{ .sm = 4, .md = 6, .lg = 8, .xl = 12 },
            },
            .type = typography(a.density),
            .metrics = metrics(a.density),
        };
    }
};

fn typography(d: Density) Typography {
    const k: f32 = if (d == .compact) 0 else 1;
    return .{
        .h1 = .{ .size = 30 + 2 * k, .line_height = 36 + 2 * k, .weight = .bold },
        .h2 = .{ .size = 24 + k, .line_height = 30 + k, .weight = .semibold },
        .h3 = .{ .size = 20, .line_height = 26, .weight = .semibold },
        .h4 = .{ .size = 16 + k, .line_height = 22 + k, .weight = .semibold },
        .lead = .{ .size = 17 + k, .line_height = 26 },
        .body = .{ .size = 13 + k, .line_height = 20 + k },
        .small = .{ .size = 12, .line_height = 16, .weight = .medium },
        .muted = .{ .size = 12 + k, .line_height = 18 },
        .code = .{ .size = 12 + k, .line_height = 18 + k, .mono = true },
        .kbd = .{ .size = 11, .line_height = 14, .weight = .medium, .mono = true },
    };
}

fn metrics(d: Density) Metrics {
    return switch (d) {
        .compact => .{ .control_h = 28, .control_h_sm = 24, .control_h_lg = 34, .pad_x = 10, .pad_y = 4, .gap = 6, .icon = 16, .icon_sm = 14, .row_h = 28, .menu_item_h = 26, .switch_w = 32, .switch_h = 18, .checkbox = 14, .slider_thumb = 14 },
        .comfortable => .{ .control_h = 36, .control_h_sm = 32, .control_h_lg = 40, .pad_x = 14, .pad_y = 8, .gap = 8, .icon = 16, .icon_sm = 14, .row_h = 40, .menu_item_h = 32, .switch_w = 36, .switch_h = 20, .checkbox = 16, .slider_thumb = 16 },
    };
}

fn baseColors(t: ThemeName) SemanticColors {
    const h = Color.hex;
    return switch (t) {
        .light => .{
            .background = h(0xffffff),
            .foreground = h(0x09090b),
            .card = h(0xffffff),
            .card_foreground = h(0x09090b),
            .popover = h(0xffffff),
            .popover_foreground = h(0x09090b),
            .primary = h(0x18181b),
            .primary_foreground = h(0xfafafa),
            .secondary = h(0xf4f4f5),
            .secondary_foreground = h(0x18181b),
            .muted = h(0xf4f4f5),
            .muted_foreground = h(0x71717a),
            .accent = h(0xf4f4f5),
            .accent_foreground = h(0x18181b),
            .destructive = h(0xdc2626),
            .destructive_foreground = h(0xfafafa),
            .border = h(0xe4e4e7),
            .input = h(0xe4e4e7),
            .ring = h(0x18181b),
            .chart = .{ h(0xe76e50), h(0x2a9d90), h(0x274754), h(0xe8c468), h(0xf4a462) },
            .success = h(0x16a34a),
            .warning = h(0xb45309),
            .@"error" = h(0xdc2626),
            .info = h(0x2563eb),
            .overlay = h(0x000000).withAlpha(128),
        },
        .graphite => .{
            .background = h(0x111113),
            .foreground = h(0xfafafa),
            .card = h(0x18181b),
            .card_foreground = h(0xfafafa),
            .popover = h(0x1c1c1f),
            .popover_foreground = h(0xfafafa),
            .primary = h(0xfafafa),
            .primary_foreground = h(0x18181b),
            .secondary = h(0x27272a),
            .secondary_foreground = h(0xfafafa),
            .muted = h(0x27272a),
            .muted_foreground = h(0xa1a1aa),
            .accent = h(0x27272a),
            .accent_foreground = h(0xfafafa),
            .destructive = h(0xef4444),
            .destructive_foreground = h(0xfafafa),
            .border = h(0x2e2e33),
            .input = h(0x34343a),
            .ring = h(0xd4d4d8),
            .chart = .{ h(0x2662d9), h(0x2eb88a), h(0xe88c30), h(0xaf57db), h(0xe23670) },
            .success = h(0x22c55e),
            .warning = h(0xf59e0b),
            .@"error" = h(0xef4444),
            .info = h(0x60a5fa),
            .overlay = h(0x000000).withAlpha(160),
        },
        .contrast => .{
            .background = h(0x000000),
            .foreground = h(0xffffff),
            .card = h(0x000000),
            .card_foreground = h(0xffffff),
            .popover = h(0x000000),
            .popover_foreground = h(0xffffff),
            .primary = h(0xffffff),
            .primary_foreground = h(0x000000),
            .secondary = h(0x1f1f1f),
            .secondary_foreground = h(0xffffff),
            .muted = h(0x1a1a1a),
            .muted_foreground = h(0xd4d4d4),
            .accent = h(0x333333),
            .accent_foreground = h(0xffffff),
            .destructive = h(0xff5c5c),
            .destructive_foreground = h(0x000000),
            .border = h(0xffffff),
            .input = h(0xffffff),
            .ring = h(0xffd60a),
            .chart = .{ h(0x4dabff), h(0x5cff9d), h(0xffd60a), h(0xff8ad8), h(0xff9f40) },
            .success = h(0x5cff9d),
            .warning = h(0xffd60a),
            .@"error" = h(0xff5c5c),
            .info = h(0x4dabff),
            .overlay = h(0x000000).withAlpha(200),
        },
        .mowa_obsidian => mowa(.{ .bg = 0x09090b, .card = 0x111113, .pop = 0x18181b, .muted = 0x1c1c20, .border = 0x27272a, .input = 0x2e2e34, .fg = 0xfafafa, .mfg = 0xa1a1aa, .primary = 0xfafafa, .pfg = 0x09090b, .dark = true }),
        .mowa_slate => mowa(.{ .bg = 0x0b0f14, .card = 0x111822, .pop = 0x16202d, .muted = 0x1e293b, .border = 0x1e293b, .input = 0x334155, .fg = 0xf1f5f9, .mfg = 0x94a3b8, .primary = 0x38bdf8, .pfg = 0x082f49, .dark = true }),
        .mowa_paper => mowa(.{ .bg = 0xfafafa, .card = 0xffffff, .pop = 0xffffff, .muted = 0xf4f4f5, .border = 0xe4e4e7, .input = 0xd4d4d8, .fg = 0x09090b, .mfg = 0x71717a, .primary = 0x18181b, .pfg = 0xfafafa, .dark = false }),
        .mowa_terminal => mowa(.{ .bg = 0x0d1117, .card = 0x161b22, .pop = 0x1c2128, .muted = 0x21262d, .border = 0x30363d, .input = 0x30363d, .fg = 0xe6edf3, .mfg = 0x8b949e, .primary = 0x58a6ff, .pfg = 0x0d1117, .dark = true }),
    };
}

const MowaSpec = struct { bg: u32, card: u32, pop: u32, muted: u32, border: u32, input: u32, fg: u32, mfg: u32, primary: u32, pfg: u32, dark: bool };

/// MOWA palettes: monochrome surfaces with 1px hairlines; status colors stay semantic.
fn mowa(m: MowaSpec) SemanticColors {
    const h = Color.hex;
    return .{
        .background = h(m.bg),
        .foreground = h(m.fg),
        .card = h(m.card),
        .card_foreground = h(m.fg),
        .popover = h(m.pop),
        .popover_foreground = h(m.fg),
        .primary = h(m.primary),
        .primary_foreground = h(m.pfg),
        .secondary = h(m.muted),
        .secondary_foreground = h(m.fg),
        .muted = h(m.muted),
        .muted_foreground = h(m.mfg),
        .accent = h(m.muted),
        .accent_foreground = h(m.fg),
        .destructive = h(if (m.dark) 0xf87171 else 0xdc2626),
        .destructive_foreground = h(if (m.dark) 0x09090b else 0xffffff),
        .border = h(m.border),
        .input = h(m.input),
        .ring = h(m.primary),
        .chart = if (m.dark)
            .{ h(0x60a5fa), h(0x34d399), h(0xfbbf24), h(0xc084fc), h(0xf472b6) }
        else
            .{ h(0x2563eb), h(0x059669), h(0xd97706), h(0x9333ea), h(0xdb2777) },
        .success = h(if (m.dark) 0x4ade80 else 0x15803d),
        .warning = h(if (m.dark) 0xfbbf24 else 0xb45309),
        .@"error" = h(if (m.dark) 0xf87171 else 0xdc2626),
        .info = h(if (m.dark) 0x60a5fa else 0x1d4ed8),
        .overlay = h(0x000000).withAlpha(if (m.dark) 180 else 110),
    };
}

fn accentColor(a: Accent, t: ThemeName) ?Color {
    const dark = !t.isLight();
    return switch (a) {
        .neutral => null,
        .blue => Color.hex(if (dark) 0x3b82f6 else 0x2563eb),
        .violet => Color.hex(if (dark) 0x8b5cf6 else 0x7c3aed),
        .green => Color.hex(if (dark) 0x22c55e else 0x16a34a),
        .orange => Color.hex(if (dark) 0xf97316 else 0xea580c),
        .rose => Color.hex(if (dark) 0xf43f5e else 0xe11d48),
    };
}

/// Apply an arbitrary brand color (e.g. a Zevui accent) with the same rules as the
/// built-in accents: only primary/ring change, contrast keeps black/white primary.
pub fn applyCustomAccent(c: *SemanticColors, t: ThemeName, col: Color) void {
    if (t == .contrast) {
        c.ring = col;
        return;
    }
    c.primary = col;
    c.ring = col;
    c.primary_foreground = if (col.contrastRatio(Color.hex(0xffffff)) >= col.contrastRatio(Color.hex(0x000000))) Color.hex(0xffffff) else Color.hex(0x000000);
}

/// Accent colors only change primary/ring — semantic status colors stay independent.
fn applyAccent(c: *SemanticColors, t: ThemeName, a: Accent) void {
    const col = accentColor(a, t) orelse return;
    if (t == .contrast) {
        c.ring = col;
        return; // contrast keeps black/white primary for guaranteed legibility
    }
    c.primary = col;
    c.ring = col;
    c.primary_foreground = if (col.contrastRatio(Color.hex(0xffffff)) >= col.contrastRatio(Color.hex(0x000000))) Color.hex(0xffffff) else Color.hex(0x000000);
}

test "every theme/accent/density resolves with legible primary and body text" {
    const E = @import("enums.zig");
    for (E.values(ThemeName)) |th| {
        for (E.values(Accent)) |ac| {
            for (E.values(Density)) |de| {
                const t = Tokens.resolve(.{ .theme = th, .accent = ac, .density = de });
                try std.testing.expect(t.colors.foreground.contrastRatio(t.colors.background) >= 7.0);
                try std.testing.expect(t.colors.primary_foreground.contrastRatio(t.colors.primary) >= 4.5);
                try std.testing.expect(t.colors.muted_foreground.contrastRatio(t.colors.background) >= 4.5);
                try std.testing.expect(t.metrics.control_h > t.metrics.icon);
            }
        }
    }
}

test "MOWA themes match spec and keep status colors independent of accent" {
    const E = @import("enums.zig");
    const o = Tokens.resolve(.{ .theme = .mowa_obsidian });
    try std.testing.expect(o.colors.background.eql(Color.hex(0x09090b)));
    try std.testing.expect(o.colors.border.eql(Color.hex(0x27272a)));
    const s = Tokens.resolve(.{ .theme = .mowa_slate });
    try std.testing.expect(s.colors.primary.eql(Color.hex(0x38bdf8)));
    for (E.values(ThemeName)) |th| {
        const a = Tokens.resolve(.{ .theme = th, .accent = .rose });
        const b = Tokens.resolve(.{ .theme = th, .accent = .green });
        try std.testing.expect(a.colors.success.eql(b.colors.success));
        try std.testing.expect(a.colors.@"error".eql(b.colors.@"error"));
        try std.testing.expect(a.colors.success.contrastRatio(a.colors.background) >= 3.0);
    }
}

test "accent keeps semantic status colors" {
    const a = Tokens.resolve(.{ .accent = .rose });
    const b = Tokens.resolve(.{ .accent = .neutral });
    try std.testing.expect(a.colors.success.eql(b.colors.success));
    try std.testing.expect(!a.colors.primary.eql(b.colors.primary));
}

/// Elevation ladder: canvas < surface < elevated < popover, plus 1px hairline borders.
pub const Surfaces = struct {
    bg_canvas: Color,
    bg_surface: Color,
    bg_elevated: Color,
    bg_popover: Color,
    border_subtle: Color,
    border_default: Color,
    border_focus: Color,
    fg_primary: Color,
    fg_muted: Color,
};

pub fn surfaces(t: *const Tokens) Surfaces {
    const c = t.colors;
    const light = t.appearance.theme.isLight();
    const toward = if (light) Color.hex(0x000000) else Color.hex(0xffffff);
    const canvas = c.background;
    const surface = if (c.card.eql(canvas)) canvas.mix(toward, if (light) 0.015 else 0.03) else c.card;
    const elevated = surface.mix(toward, if (light) 0.02 else 0.035);
    const popover = if (c.popover.eql(canvas) or c.popover.eql(surface)) elevated.mix(toward, if (light) 0.0 else 0.02) else c.popover;
    return .{
        .bg_canvas = canvas,
        .bg_surface = surface,
        .bg_elevated = elevated,
        .bg_popover = popover,
        .border_subtle = canvas.mix(c.border, 0.6),
        .border_default = c.border,
        .border_focus = c.ring,
        .fg_primary = c.foreground,
        .fg_muted = c.muted_foreground,
    };
}

/// Semantic typography roles mapped onto the existing scale.
pub const TypeRole = enum { display, heading, title, body, caption, mono };

pub fn typeRole(t: *const Tokens, role: TypeRole) TextStyle {
    return switch (role) {
        .display => t.type.h1,
        .heading => t.type.h2,
        .title => t.type.h4,
        .body => t.type.body,
        .caption => t.type.small,
        .mono => t.type.code,
    };
}

/// Explicit, allocation-free theme overrides (no global mutable state).
pub const Overrides = struct {
    accent: ?Color = null,
    radius: ?Radius = null,
    reduced_motion: ?bool = null,
    colors: ?SemanticColors = null,
    icons: ?icon_port.Provider = null,
};

pub fn resolveWith(a: Appearance, o: Overrides) Tokens {
    var t = Tokens.resolve(a);
    if (o.colors) |c| t.colors = c;
    if (o.accent) |col| applyCustomAccent(&t.colors, a.theme, col);
    if (o.radius) |r| t.radius = r;
    if (o.reduced_motion) |rm| t.motion.reduced_motion = rm;
    if (o.icons) |p| t.icons = p;
    return t;
}

test "surface ladder steps are distinct and borders are hairline-visible on dark and light" {
    const E = @import("enums.zig");
    for (E.values(ThemeName)) |th| {
        const t = Tokens.resolve(.{ .theme = th });
        const s = surfaces(&t);
        if (th != .contrast) {
            try std.testing.expect(!s.bg_surface.eql(s.bg_canvas));
            try std.testing.expect(!s.bg_elevated.eql(s.bg_surface));
        }
        try std.testing.expect(s.fg_primary.contrastRatio(s.bg_popover) >= 7.0);
        try std.testing.expect(s.fg_muted.contrastRatio(s.bg_elevated) >= 4.0);
        try std.testing.expect(s.border_default.contrastRatio(s.bg_canvas) >= 1.15);
    }
}

test "spacing is a strict 4px grid and type roles are ordered" {
    for (Spacing.scale_default) |v| try std.testing.expectEqual(@as(f32, 0), @mod(v, 4));
    const t = Tokens.resolve(.{ .density = .comfortable });
    try std.testing.expect(typeRole(&t, .display).size > typeRole(&t, .heading).size);
    try std.testing.expect(typeRole(&t, .heading).size > typeRole(&t, .body).size);
    try std.testing.expect(typeRole(&t, .body).size >= typeRole(&t, .caption).size);
    try std.testing.expect(typeRole(&t, .mono).mono);
}

test "overrides are explicit and keep primary legible" {
    const t = resolveWith(.{ .theme = .light }, .{ .accent = Color.hex(0x7c3aed), .reduced_motion = true });
    try std.testing.expect(t.motion.reduced_motion);
    try std.testing.expect(t.colors.primary.eql(Color.hex(0x7c3aed)));
    try std.testing.expect(t.colors.primary_foreground.contrastRatio(t.colors.primary) >= 4.5);
}
