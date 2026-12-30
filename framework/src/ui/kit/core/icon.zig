//! Abstract icon port: semantic icon ids, size/tone contract and accessibility rules.
//! Zero dependencies on DVUI, ZStack or ZLucide; adapters provide the vector bytes.
const std = @import("std");
const Color = @import("color.zig").Color;

/// Semantic icon set used by the kit. Tag names are the snake_case ZLucide identifiers,
/// so the ZLucide adapter resolves them with `@field(lucide.icons, @tagName(id))`.
pub const IconId = enum {
    chevron_down,
    chevron_up,
    chevron_left,
    chevron_right,
    chevrons_left,
    chevrons_right,
    check,
    x,
    plus,
    minus,
    search,
    calendar,
    clock,
    arrow_up,
    arrow_down,
    arrow_up_down,
    folder,
    folder_open,
    file,
    loader_circle,
    info,
    circle_check,
    triangle_alert,
    circle_x,
    sun,
    moon,
    copy,
    eye,
    eye_off,
    menu,
    panel_left,
    ellipsis,
    terminal,
    code,
    message_square,
    sparkles,
    settings,
    command,
    grip_vertical,
    external_link,
    trash_2,
    refresh_cw,
    list_filter,
    circle_dot,
    bot,

    /// Upstream kebab-case name (`chevron-down`), used for copy-to-clipboard and docs.
    pub fn name(id: IconId) []const u8 {
        return kebab_names[@backingInt(id)];
    }

    /// Latin-1 text fallback used when no vector provider is linked (minimal builds).
    pub fn fallback(id: IconId) []const u8 {
        return switch (id) {
            .chevron_down => "v",
            .chevron_up => "^",
            .chevron_left => "<",
            .chevron_right => ">",
            .chevrons_left => "<<",
            .chevrons_right => ">>",
            .check, .circle_check => "v",
            .x, .circle_x => "\u{d7}",
            .plus => "+",
            .minus => "-",
            .search => "?",
            .calendar => "[#]",
            .clock => "(t)",
            .arrow_up => "^",
            .arrow_down => "v",
            .arrow_up_down => "\u{b1}",
            .folder, .folder_open => "[+]",
            .file => "[ ]",
            .loader_circle => "...",
            .info => "i",
            .triangle_alert => "!",
            .sun => "\u{a4}",
            .moon => ")",
            .copy => "\u{a7}",
            .eye => "o",
            .eye_off => "-",
            .menu, .panel_left => "\u{b7}\u{b7}\u{b7}",
            .ellipsis => "...",
            .terminal => ">_",
            .code => "</>",
            .message_square => "\u{bb}",
            .sparkles => "*",
            .settings => "\u{a4}",
            .command => "^K",
            .grip_vertical => ":",
            .external_link => "\u{bb}",
            .trash_2 => "\u{d7}",
            .refresh_cw => "\u{ae}",
            .list_filter => "=",
            .circle_dot => "\u{b7}",
            .bot => "@",
        };
    }
};

const kebab_names = blk: {
    const tags = @typeInfo(IconId).@"enum".field_names;
    var out: [tags.len][]const u8 = undefined;
    for (tags, 0..) |tag, i| {
        var buf: [tag.len]u8 = undefined;
        for (tag, 0..) |c, j| buf[j] = if (c == '_') '-' else c;
        const final = buf;
        out[i] = &final;
    }
    break :blk out;
};

/// Semantic size presets aligned to control/text line heights.
pub const Size = enum {
    xs,
    sm,
    md,
    lg,
    xl,

    pub fn px(s: Size) f32 {
        return switch (s) {
            .xs => 12,
            .sm => 14,
            .md => 16,
            .lg => 20,
            .xl => 24,
        };
    }
    /// Largest preset that leaves at least 8px of vertical breathing room in a control.
    pub fn forControl(control_h: f32) Size {
        inline for (.{ Size.xl, Size.lg, Size.md, Size.sm }) |s| if (s.px() + 8 <= control_h) return s;
        return .xs;
    }
    /// Stroke width that keeps the visual weight constant across sizes (Lucide draws at 2/24).
    pub fn strokeWidth(s: Size) f32 {
        return switch (s) {
            .xs, .sm => 2.25,
            .md => 2,
            .lg, .xl => 1.75,
        };
    }
};

/// Color role inherited from the active theme tokens.
pub const Tone = enum {
    fg_primary,
    fg_muted,
    accent,
    on_accent,
    danger,
    success,
    warning,
    info,

    pub fn color(tone: Tone, t: anytype) Color {
        return switch (tone) {
            .fg_primary => t.colors.foreground,
            .fg_muted => t.colors.muted_foreground,
            .accent => t.colors.primary,
            .on_accent => t.colors.primary_foreground,
            .danger => t.colors.@"error",
            .success => t.colors.success,
            .warning => t.colors.warning,
            .info => t.colors.info,
        };
    }
};

/// Supported vector encodings. ZLucide ships TinyVG v1; DVUI renders TinyVG natively.
pub const Format = enum { tinyvg };

/// Port implemented by icon adapters (ZLucide today). `null` bytes mean "use fallback text".
pub const Provider = struct {
    ctx: ?*const anyopaque = null,
    format: Format = .tinyvg,
    bytesFn: *const fn (ctx: ?*const anyopaque, id: IconId) ?[]const u8,

    pub fn bytes(p: Provider, id: IconId) ?[]const u8 {
        return p.bytesFn(p.ctx, id);
    }

    /// Provider used by minimal builds: every icon degrades to its Latin-1 fallback.
    pub const none: Provider = .{ .bytesFn = noBytes };
    fn noBytes(_: ?*const anyopaque, _: IconId) ?[]const u8 {
        return null;
    }
};

/// Accessibility contract: decorative icons are hidden from the accessible tree;
/// standalone icons (icon-only buttons, status glyphs without text) need a label.
pub const Role = enum { decorative, standalone };

pub const A11yError = error{MissingAccessibleLabel};

pub fn checkA11y(role: Role, label: ?[]const u8) A11yError!void {
    if (role == .decorative) return;
    const l = label orelse return error.MissingAccessibleLabel;
    if (std.mem.trim(u8, l, " \t").len == 0) return error.MissingAccessibleLabel;
}

/// Name exposed to assistive technology: decorative icons expose nothing.
pub fn accessibleName(role: Role, label: ?[]const u8) ?[]const u8 {
    return if (role == .decorative) null else label;
}

const tt = std.testing;

test "kebab names mirror the snake_case ids" {
    try tt.expectEqualStrings("chevron-down", IconId.chevron_down.name());
    try tt.expectEqualStrings("trash-2", IconId.trash_2.name());
    try tt.expectEqualStrings("x", IconId.x.name());
}

test "fallbacks are non-empty Latin-1 so DVUI's default font can draw them" {
    for (std.enums.values(IconId)) |id| {
        const s = id.fallback();
        try tt.expect(s.len > 0);
        var it = (try std.unicode.Utf8View.init(s)).iterator();
        while (it.nextCodepoint()) |cp| try tt.expect(cp <= 0xff);
    }
}

test "accessibility: standalone icons need a label, decorative ones expose none" {
    try checkA11y(.decorative, null);
    try tt.expectError(error.MissingAccessibleLabel, checkA11y(.standalone, null));
    try tt.expectError(error.MissingAccessibleLabel, checkA11y(.standalone, "  "));
    try checkA11y(.standalone, "Close");
    try tt.expectEqual(@as(?[]const u8, null), accessibleName(.decorative, "Close"));
}

test "none provider always falls back" {
    try tt.expectEqual(@as(?[]const u8, null), Provider.none.bytes(.search));
}
