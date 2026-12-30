//! `Sx` — GPUI/Tailwind-style style description for ZevUI elements.
//!
//! Pure data + fluent builder, zero DVUI/ZStack/ZLucide dependency (lives in kit/core).
//! Two equivalent front-ends:
//!   * fluent:   `Sx.init().flexCol().gap(4).px(4).bg(.surface).rounded(.md)`
//!   * utility:  `cls("flex flex-col gap-4 px-4 bg-surface rounded-md")` — parsed at
//!               comptime; unknown utilities are compile errors, zero runtime cost.
//! Spacing follows the 4px grid: `gap(4)` / `gap-4` = 16px (Tailwind semantics).
const std = @import("std");
const Color = @import("color.zig").Color;
const tokens = @import("tokens.zig");
const Tokens = tokens.Tokens;

/// Theme-relative color roles. Resolved against `Tokens` at render time so a view
/// re-themes for free (dark/light/accent) without rebuilding its style.
pub const Role = enum {
    canvas,
    surface,
    elevated,
    popover,
    fg,
    muted,
    muted_fg,
    primary,
    primary_fg,
    secondary,
    secondary_fg,
    accent,
    accent_fg,
    destructive,
    destructive_fg,
    border,
    border_subtle,
    input,
    focus,
    success,
    warning,
    danger,
    info,
};

pub const Paint = union(enum) {
    role: Role,
    rgb: Color,
};

pub fn resolveRole(t: *const Tokens, r: Role) Color {
    const c = t.colors;
    const s = tokens.surfaces(t);
    return switch (r) {
        .canvas => s.bg_canvas,
        .surface => s.bg_surface,
        .elevated => s.bg_elevated,
        .popover => s.bg_popover,
        .fg => c.foreground,
        .muted => c.muted,
        .muted_fg => c.muted_foreground,
        .primary => c.primary,
        .primary_fg => c.primary_foreground,
        .secondary => c.secondary,
        .secondary_fg => c.secondary_foreground,
        .accent => c.accent,
        .accent_fg => c.accent_foreground,
        .destructive => c.destructive,
        .destructive_fg => c.destructive_foreground,
        .border => s.border_default,
        .border_subtle => s.border_subtle,
        .input => c.input,
        .focus => s.border_focus,
        .success => c.success,
        .warning => c.warning,
        .danger => c.@"error",
        .info => c.info,
    };
}
pub fn resolvePaint(t: *const Tokens, p: Paint) Color {
    return switch (p) {
        .role => |r| resolveRole(t, r),
        .rgb => |c| c,
    };
}

pub const Dir = enum { row, col };
pub const Align = enum { start, center, end };
pub const Expand = enum { none, horizontal, vertical, both };
pub const Rounded = enum { none, sm, md, lg, xl, full };
pub const TextSize = enum { sm, base, lg, xl, xl2, xl3 };
pub const Edges = struct {
    l: f32 = 0,
    t: f32 = 0,
    r: f32 = 0,
    b: f32 = 0,
    pub fn all(v: f32) Edges {
        return .{ .l = v, .t = v, .r = v, .b = v };
    }
};

const grid: f32 = 4;

pub const Sx = struct {
    dir: Dir = .col,
    gap_px: f32 = 0,
    pad: ?Edges = null,
    margin: ?Edges = null,
    fill: ?Paint = null,
    fill_hover: ?Paint = null,
    fill_press: ?Paint = null,
    stroke: ?Paint = null,
    border_px: f32 = 0,
    radius: Rounded = .none,
    color: ?Paint = null,
    size: TextSize = .base,
    min_w: f32 = 0,
    min_h: f32 = 0,
    expand: Expand = .none,
    items: Align = .start,
    justify: Align = .start,
    disabled: bool = false,

    pub fn init() Sx {
        return .{};
    }
    // layout
    pub fn flex(s: Sx) Sx {
        var o = s;
        o.dir = .row;
        return o;
    }
    pub fn flexRow(s: Sx) Sx {
        return s.flex();
    }
    pub fn flexCol(s: Sx) Sx {
        var o = s;
        o.dir = .col;
        return o;
    }
    pub fn gap(s: Sx, steps: f32) Sx {
        var o = s;
        o.gap_px = steps * grid;
        return o;
    }
    pub fn itemsCenter(s: Sx) Sx {
        var o = s;
        o.items = .center;
        return o;
    }
    pub fn itemsEnd(s: Sx) Sx {
        var o = s;
        o.items = .end;
        return o;
    }
    pub fn justifyCenter(s: Sx) Sx {
        var o = s;
        o.justify = .center;
        return o;
    }
    pub fn justifyEnd(s: Sx) Sx {
        var o = s;
        o.justify = .end;
        return o;
    }
    pub fn sizeFull(s: Sx) Sx {
        var o = s;
        o.expand = .both;
        return o;
    }
    pub fn wFull(s: Sx) Sx {
        var o = s;
        o.expand = if (s.expand == .vertical or s.expand == .both) .both else .horizontal;
        return o;
    }
    pub fn hFull(s: Sx) Sx {
        var o = s;
        o.expand = if (s.expand == .horizontal or s.expand == .both) .both else .vertical;
        return o;
    }
    pub fn minW(s: Sx, px_: f32) Sx {
        var o = s;
        o.min_w = px_;
        return o;
    }
    pub fn minH(s: Sx, px_: f32) Sx {
        var o = s;
        o.min_h = px_;
        return o;
    }
    // spacing (4px grid steps)
    pub fn p(s: Sx, steps: f32) Sx {
        var o = s;
        o.pad = Edges.all(steps * grid);
        return o;
    }
    pub fn px(s: Sx, steps: f32) Sx {
        var o = s;
        var e = s.pad orelse Edges{};
        e.l = steps * grid;
        e.r = steps * grid;
        o.pad = e;
        return o;
    }
    pub fn py(s: Sx, steps: f32) Sx {
        var o = s;
        var e = s.pad orelse Edges{};
        e.t = steps * grid;
        e.b = steps * grid;
        o.pad = e;
        return o;
    }
    pub fn m(s: Sx, steps: f32) Sx {
        var o = s;
        o.margin = Edges.all(steps * grid);
        return o;
    }
    // paint
    pub fn bg(s: Sx, r: Role) Sx {
        var o = s;
        o.fill = .{ .role = r };
        return o;
    }
    pub fn bgRgb(s: Sx, hex: u24) Sx {
        var o = s;
        o.fill = .{ .rgb = Color.hex(hex) };
        return o;
    }
    /// GPUI `.hover(|s| s.bg(..))` equivalent (Zig has no closures; hover is data).
    pub fn hoverBg(s: Sx, r: Role) Sx {
        var o = s;
        o.fill_hover = .{ .role = r };
        return o;
    }
    pub fn activeBg(s: Sx, r: Role) Sx {
        var o = s;
        o.fill_press = .{ .role = r };
        return o;
    }
    pub fn border1(s: Sx) Sx {
        var o = s;
        o.border_px = 1;
        if (o.stroke == null) o.stroke = .{ .role = .border };
        return o;
    }
    pub fn borderColor(s: Sx, r: Role) Sx {
        var o = s;
        o.stroke = .{ .role = r };
        if (o.border_px == 0) o.border_px = 1;
        return o;
    }
    pub fn rounded(s: Sx, r: Rounded) Sx {
        var o = s;
        o.radius = r;
        return o;
    }
    pub fn text(s: Sx, r: Role) Sx {
        var o = s;
        o.color = .{ .role = r };
        return o;
    }
    pub fn textRgb(s: Sx, hex: u24) Sx {
        var o = s;
        o.color = .{ .rgb = Color.hex(hex) };
        return o;
    }
    pub fn textSize(s: Sx, z: TextSize) Sx {
        var o = s;
        o.size = z;
        return o;
    }
    pub fn textXl(s: Sx) Sx {
        return s.textSize(.xl);
    }
    pub fn text3xl(s: Sx) Sx {
        return s.textSize(.xl3);
    }
    pub fn disable(s: Sx, on: bool) Sx {
        var o = s;
        o.disabled = on;
        return o;
    }
    /// Right-biased merge: every field set in `b` (differs from default) wins.
    pub fn merge(a: Sx, b: Sx) Sx {
        var o = a;
        const d: Sx = .{};
        inline for (@typeInfo(Sx).@"struct".field_names) |name| {
            if (!std.meta.eql(@field(b, name), @field(d, name))) @field(o, name) = @field(b, name);
        }
        return o;
    }

    pub fn radiusPx(s: Sx, t: *const Tokens) f32 {
        return switch (s.radius) {
            .none => 0,
            .sm => t.radius.sm,
            .md => t.radius.md,
            .lg => t.radius.lg,
            .xl => t.radius.xl,
            .full => t.radius.full,
        };
    }
};

fn roleFromName(comptime name: []const u8) ?Role {
    const aliases = .{
        .{ "background", Role.canvas },                 .{ "card", Role.surface },                          .{ "foreground", Role.fg },
        .{ "subtle", Role.border_subtle },              .{ "ring", Role.focus },                            .{ "error", Role.danger },
        .{ "muted-foreground", Role.muted_fg },         .{ "primary-foreground", Role.primary_fg },         .{ "accent-foreground", Role.accent_fg },
        .{ "secondary-foreground", Role.secondary_fg }, .{ "destructive-foreground", Role.destructive_fg }, .{ "border-subtle", Role.border_subtle },
    };
    inline for (aliases) |a| if (comptime std.mem.eql(u8, a[0], name)) return a[1];
    var buf: [name.len]u8 = undefined;
    for (name, 0..) |ch, i| buf[i] = if (ch == '-') '_' else ch;
    const final = buf;
    return std.meta.stringToEnum(Role, &final);
}

fn num(comptime tok: []const u8, comptime v: []const u8) f32 {
    if (comptime std.mem.indexOfScalar(u8, v, '.') != null)
        return comptime std.fmt.parseFloat(f32, v) catch @compileError("zevui.cls: bad number in '" ++ tok ++ "'");
    return comptime @floatFromInt(std.fmt.parseInt(u32, v, 10) catch @compileError("zevui.cls: bad number in '" ++ tok ++ "'"));
}

fn hexColor(comptime tok: []const u8, comptime v: []const u8) Color {
    // `bg-[#1e1e2e]`
    if (v.len != 9 or v[0] != '[' or v[1] != '#' or v[8] != ']') @compileError("zevui.cls: expected [#rrggbb] in '" ++ tok ++ "'");
    return Color.hex(comptime std.fmt.parseInt(u24, v[2..8], 16) catch @compileError("zevui.cls: bad hex in '" ++ tok ++ "'"));
}

fn applyUtility(comptime s0: Sx, comptime tok: []const u8) Sx {
    const eq = std.mem.eql;
    const starts = std.mem.startsWith;
    var s = s0;
    if (comptime starts(u8, tok, "hover:bg-")) {
        const r = roleFromName(tok[9..]) orelse @compileError("zevui.cls: unknown color role in '" ++ tok ++ "'");
        return s.hoverBg(r);
    }
    if (comptime starts(u8, tok, "active:bg-")) {
        const r = roleFromName(tok[10..]) orelse @compileError("zevui.cls: unknown color role in '" ++ tok ++ "'");
        return s.activeBg(r);
    }
    if (eq(u8, tok, "flex") or eq(u8, tok, "flex-row")) return s.flex();
    if (eq(u8, tok, "flex-col")) return s.flexCol();
    if (eq(u8, tok, "items-center")) return s.itemsCenter();
    if (eq(u8, tok, "items-end")) return s.itemsEnd();
    if (eq(u8, tok, "items-start")) return s;
    if (eq(u8, tok, "justify-center")) return s.justifyCenter();
    if (eq(u8, tok, "justify-end")) return s.justifyEnd();
    if (eq(u8, tok, "justify-start")) return s;
    if (eq(u8, tok, "size-full")) return s.sizeFull();
    if (eq(u8, tok, "w-full")) return s.wFull();
    if (eq(u8, tok, "h-full")) return s.hFull();
    if (eq(u8, tok, "border")) return s.border1();
    if (eq(u8, tok, "rounded")) return s.rounded(.sm);
    if (eq(u8, tok, "disabled")) return s.disable(true);
    if (comptime starts(u8, tok, "rounded-")) {
        return s.rounded(std.meta.stringToEnum(Rounded, tok[8..]) orelse @compileError("zevui.cls: unknown radius '" ++ tok ++ "'"));
    }
    if (comptime starts(u8, tok, "text-")) {
        const v = tok[5..];
        const sizes = .{ .{ "sm", TextSize.sm }, .{ "base", TextSize.base }, .{ "lg", TextSize.lg }, .{ "xl", TextSize.xl }, .{ "2xl", TextSize.xl2 }, .{ "3xl", TextSize.xl3 } };
        inline for (sizes) |z| if (comptime eq(u8, z[0], v)) return s.textSize(z[1]);
        if (v[0] == '[') {
            s.color = .{ .rgb = hexColor(tok, v) };
            return s;
        }
        return s.text(roleFromName(v) orelse @compileError("zevui.cls: unknown text utility '" ++ tok ++ "'"));
    }
    if (comptime starts(u8, tok, "bg-")) {
        const v = tok[3..];
        if (v[0] == '[') {
            s.fill = .{ .rgb = hexColor(tok, v) };
            return s;
        }
        return s.bg(roleFromName(v) orelse @compileError("zevui.cls: unknown color role in '" ++ tok ++ "'"));
    }
    if (comptime starts(u8, tok, "border-")) {
        const v = tok[7..];
        if (v[0] >= '0' and v[0] <= '9') {
            s.border_px = num(tok, v);
            if (s.stroke == null) s.stroke = .{ .role = .border };
            return s;
        }
        return s.borderColor(roleFromName(v) orelse @compileError("zevui.cls: unknown border color '" ++ tok ++ "'"));
    }
    const spacing = .{ "gap-", "px-", "py-", "p-", "m-", "min-w-", "min-h-" };
    inline for (spacing) |pre| if (comptime starts(u8, tok, pre)) {
        const v = num(tok, tok[pre.len..]);
        if (comptime eq(u8, pre, "gap-")) return s.gap(v);
        if (comptime eq(u8, pre, "px-")) return s.px(v);
        if (comptime eq(u8, pre, "py-")) return s.py(v);
        if (comptime eq(u8, pre, "p-")) return s.p(v);
        if (comptime eq(u8, pre, "m-")) return s.m(v);
        if (comptime eq(u8, pre, "min-w-")) return s.minW(v * grid);
        if (comptime eq(u8, pre, "min-h-")) return s.minH(v * grid);
    };
    @compileError("zevui.cls: unknown utility '" ++ tok ++ "'");
}

/// Tailwind-like utility string → `Sx`, evaluated entirely at compile time.
pub fn cls(comptime src: []const u8) Sx {
    return comptime parseCls(src);
}
fn parseCls(comptime src: []const u8) Sx {
    @setEvalBranchQuota(200_000);
    var s: Sx = .{};
    var it = std.mem.tokenizeAny(u8, src, " \t\n");
    while (it.next()) |tok| s = applyUtility(s, tok);
    return s;
}

test "fluent and utility front-ends agree" {
    const a = comptime cls("flex flex-col gap-4 px-4 py-2 bg-surface hover:bg-muted rounded-md border text-xl text-muted-foreground items-center justify-center size-full");
    const b = Sx.init().flex().flexCol().gap(4).px(4).py(2).bg(.surface).hoverBg(.muted).rounded(.md).border1().textXl().text(.muted_fg).itemsCenter().justifyCenter().sizeFull();
    try std.testing.expect(std.meta.eql(a, b));
    try std.testing.expectEqual(@as(f32, 16), a.gap_px);
    try std.testing.expectEqual(Edges{ .l = 16, .t = 8, .r = 16, .b = 8 }, a.pad.?);
}

test "arbitrary hex colors and border widths" {
    const s = comptime cls("bg-[#1e1e2e] text-[#cdd6f4] border-2 border-focus");
    try std.testing.expectEqual(Color.hex(0x1e1e2e), s.fill.?.rgb);
    try std.testing.expectEqual(Color.hex(0xcdd6f4), s.color.?.rgb);
    try std.testing.expectEqual(@as(f32, 2), s.border_px);
    try std.testing.expectEqual(Role.focus, s.stroke.?.role);
}

test "merge is right-biased and keeps unset fields" {
    const base = Sx.init().px(4).bg(.surface).rounded(.md);
    const m_ = base.merge(Sx.init().bg(.primary));
    try std.testing.expectEqual(Role.primary, m_.fill.?.role);
    try std.testing.expectEqual(Rounded.md, m_.radius);
    try std.testing.expect(m_.pad != null);
}

test "roles resolve on every theme" {
    for (std.meta.tags(tokens.ThemeName)) |th| {
        const t = Tokens.resolve(.{ .theme = th });
        for (std.meta.tags(Role)) |r| _ = resolveRole(&t, r);
        try std.testing.expect(resolveRole(&t, .surface).eql(tokens.surfaces(&t).bg_surface));
    }
}
