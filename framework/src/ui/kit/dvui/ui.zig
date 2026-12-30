//! DVUI adapter kernel: boxes, labels, buttons, hairlines, dots and hover built ONLY from DVUI call
//! shapes Zevui already uses (box/label/button/textEntry/checkbox/grid/tooltip). Every helper takes the
//! caller's `src` + `id` (id_extra) so repeated calls never collide, and never adds `gravity_y` unless
//! the caller states the parent is a horizontal row (`in_row = true`).
const std = @import("std");
const dvui = @import("dvui");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const style = @import("../core/style.zig");

pub const Src = std.builtin.SourceLocation;
/// DVUI's widget options type, derived from `dvui.button` (not named, not guessed).
pub const Opt = @typeInfo(@TypeOf(dvui.button)).@"fn".param_types[3].?;
fn boxType() type {
    return @TypeOf(dvui.box(@src(), .{}, .{}));
}
/// Whatever `dvui.box` returns in the pinned DVUI.
pub const Box = boxType();

pub const Expand = enum { none, horizontal, vertical, both };
pub const Pad = struct {
    l: f32 = 0,
    t: f32 = 0,
    r: f32 = 0,
    b: f32 = 0,
    pub fn all(v: f32) Pad {
        return .{ .l = v, .t = v, .r = v, .b = v };
    }
    pub fn xy(x: f32, y: f32) Pad {
        return .{ .l = x, .t = y, .r = x, .b = y };
    }
};
pub const Style = struct {
    fill: ?Color = null,
    border: ?Color = null,
    /// Per-side border widths (1px hairline by default when `border` is set).
    bw: Pad = Pad.all(1),
    radius: f32 = 0,
    /// null keeps DVUI's default padding/margin for that widget kind.
    pad: ?Pad = null,
    margin: ?Pad = null,
    min_w: f32 = 0,
    min_h: f32 = 0,
    expand: Expand = .none,
    /// Only valid when the parent is a horizontal row: centers vertically in that row.
    in_row: bool = false,
    font: Font = .body,
    text: ?Color = null,
};
pub const Font = enum { body, heading, title };

/// Flatten translucent kit colors onto the theme background (DVUI colors are used opaque).
pub fn flat(t: *const Tokens, c: Color) Color {
    if (c.a == 255) return c;
    return t.colors.background.mix(.{ .r = c.r, .g = c.g, .b = c.b, .a = 255 }, @as(f32, @floatFromInt(c.a)) / 255.0);
}
pub fn dc(t: *const Tokens, c: Color) dvui.ColorOrGradient {
    const f = flat(t, c);
    return .{ .color = .{ .r = f.r, .g = f.g, .b = f.b } };
}
/// Resolved paint honoring `Paint.opacity` (disabled states): every channel is blended toward
/// the background so disabled controls are visibly muted.
pub const Resolved = struct { fill: Color, text: Color, border: ?Color };
pub fn resolve(t: *const Tokens, p: style.Paint) Resolved {
    const k: f32 = @as(f32, @floatFromInt(p.opacity)) / 255.0;
    const bg = t.colors.background;
    const f = flat(t, p.fill);
    return .{
        .fill = if (p.opacity == 255) f else bg.mix(f, k),
        .text = if (p.opacity == 255) flat(t, p.text) else bg.mix(flat(t, p.text), k),
        .border = if (p.border) |b| (if (p.opacity == 255) flat(t, b) else bg.mix(flat(t, b), k)) else null,
    };
}
pub fn dim(t: *const Tokens, c: Color, k: f32) Color {
    return t.colors.background.mix(flat(t, c), k);
}

pub fn opts(t: *const Tokens, id: usize, s: Style) Opt {
    var o: Opt = .{};
    o.id_extra = id;
    if (s.fill) |f| {
        o.background = true;
        o.color_fill = dc(t, f);
    }
    if (s.border) |b| {
        o.color_border = dc(t, b);
        o.border = .{ .x = s.bw.l, .y = s.bw.t, .w = s.bw.r, .h = s.bw.b };
    } else o.border = .all(0);
    if (s.radius > 0) o.corners = .round(s.radius);
    if (s.pad) |p| o.padding = .{ .x = p.l, .y = p.t, .w = p.r, .h = p.b };
    if (s.margin) |m| o.margin = .{ .x = m.l, .y = m.t, .w = m.r, .h = m.b };
    if (s.min_w > 0 or s.min_h > 0) o.min_size_content = .{ .w = s.min_w, .h = s.min_h };
    switch (s.expand) {
        .none => {},
        .horizontal => o.expand = .horizontal,
        .vertical => o.expand = .vertical,
        .both => o.expand = .both,
    }
    if (s.in_row) o.gravity_y = 0.5;
    if (s.text) |c| o.color_text = dc(t, c);
    switch (s.font) {
        .body => {},
        .heading => o.font = .theme(.heading),
        .title => o.font = .theme(.title),
    }
    return o;
}

pub fn row(src: Src, t: *const Tokens, id: usize, s: Style) Box {
    return dvui.box(src, .{ .dir = .horizontal }, opts(t, id, s));
}
pub fn col(src: Src, t: *const Tokens, id: usize, s: Style) Box {
    return dvui.box(src, .{ .dir = .vertical }, opts(t, id, s));
}
/// Leaf rectangle (bar, dot, swatch, hairline).
pub fn rect(src: Src, t: *const Tokens, id: usize, s: Style) void {
    var ss = s;
    if (ss.pad == null) ss.pad = .{};
    var b = dvui.box(src, .{}, opts(t, id, ss));
    b.deinit();
}
pub fn spacer(src: Src, t: *const Tokens, id: usize, e: Expand) void {
    rect(src, t, id, .{ .expand = e });
}
pub fn gap(src: Src, t: *const Tokens, id: usize, w: f32, h: f32) void {
    rect(src, t, id, .{ .min_w = w, .min_h = h });
}
pub fn hline(src: Src, t: *const Tokens, id: usize, c: Color) void {
    rect(src, t, id, .{ .fill = c, .min_h = 1, .expand = .horizontal, .pad = .{}, .margin = Pad.xy(0, 4) });
}
pub fn vline(src: Src, t: *const Tokens, id: usize, c: Color, h: f32) void {
    rect(src, t, id, .{ .fill = c, .min_w = 1, .min_h = h, .in_row = true });
}
/// Filled circle (status dot, radio dot, avatar). Vector-free: a fully rounded box.
pub fn dot(src: Src, t: *const Tokens, id: usize, c: Color, d: f32, in_row: bool) void {
    rect(src, t, id, .{ .fill = c, .radius = d / 2, .min_w = d, .min_h = d, .in_row = in_row });
}

pub fn text(src: Src, t: *const Tokens, id: usize, s: []const u8, c: Color, font: Font, in_row: bool) void {
    dvui.label(src, "{s}", .{s}, opts(t, id, .{ .text = c, .font = font, .in_row = in_row }));
}
pub fn textf(src: Src, t: *const Tokens, id: usize, comptime f: []const u8, args: anytype, c: Color, in_row: bool) void {
    dvui.label(src, f, args, opts(t, id, .{ .text = c, .in_row = in_row }));
}
pub fn muted(src: Src, t: *const Tokens, id: usize, s: []const u8, in_row: bool) void {
    text(src, t, id, s, t.colors.muted_foreground, .body, in_row);
}

pub const Btn = struct {
    fill: ?Color = null,
    text: Color,
    border: ?Color = null,
    radius: f32 = 6,
    pad: Pad = Pad.xy(10, 4),
    min_w: f32 = 0,
    min_h: f32 = 0,
    expand: Expand = .none,
    in_row: bool = false,
    font: Font = .body,
};
pub fn button(src: Src, t: *const Tokens, id: usize, label: []const u8, b: Btn) bool {
    return dvui.button(src, label, .{}, opts(t, id, .{
        .fill = b.fill,
        .border = b.border,
        .radius = b.radius,
        .pad = b.pad,
        .min_w = b.min_w,
        .min_h = b.min_h,
        .expand = b.expand,
        .in_row = b.in_row,
        .text = b.text,
        .font = b.font,
    }));
}
/// Borderless text button (links, crumbs, list rows).
pub fn ghost(src: Src, t: *const Tokens, id: usize, label: []const u8, c: Color, in_row: bool) bool {
    return button(src, t, id, label, .{ .text = c, .pad = Pad.xy(4, 2), .in_row = in_row });
}

/// Pointer-over test on a box the caller just created (same API the heatmap adapter uses).
fn rectOf(b: *Box) @TypeOf(dvui.clipGet()) {
    const d = if (@typeInfo(Box) == .pointer) b.*.data() else b.data();
    return d.borderRectScale().r;
}
pub fn hovered(b: *Box) bool {
    const r = rectOf(b);
    return r.intersect(dvui.clipGet()).contains(dvui.currentWindow().mouse_pt);
}
/// Native floating tooltip anchored to a box (DVUI draws it above everything).
pub fn tooltipFor(b: *Box, id: usize, comptime f: []const u8, args: anytype, delay_ms: u32) void {
    const r = rectOf(b);
    if (r.intersect(dvui.clipGet()).contains(dvui.currentWindow().mouse_pt))
        dvui.tooltip(@src(), .{ .active_rect = r, .delay = @as(i32, @intCast(delay_ms * 1000)) }, f, args, .{ .id_extra = id });
}
pub fn refresh() void {
    dvui.refresh(null, @src(), null);
}

/// Single-line text entry on a caller-owned NUL-terminated buffer, styled as a shadcn input.
pub const Entry = struct {
    placeholder: []const u8 = "",
    password: bool = false,
    multiline: bool = false,
    invalid: bool = false,
    width: f32 = 220,
    height: f32 = 0,
    in_row: bool = false,
};
pub fn entry(src: Src, t: *const Tokens, id: usize, buf: []u8, e: Entry) bool {
    const h = if (e.height > 0) e.height else @max(t.metrics.control_h - 10, 18);
    var o = opts(t, id, .{
        .fill = t.colors.background,
        .border = if (e.invalid) t.colors.destructive else t.colors.input,
        .radius = t.radius.md,
        .pad = Pad.xy(8, 5),
        .min_w = e.width,
        .min_h = h,
        .text = t.colors.foreground,
        .in_row = e.in_row,
    });
    o.id_extra = id;
    var w = dvui.textEntry(src, .{
        .text = .{ .buffer = buf },
        .placeholder = e.placeholder,
        .password_char = if (e.password) "*" else null,
        .multiline = e.multiline,
    }, o);
    const changed = w.text_changed;
    w.deinit();
    return changed;
}
pub fn sliceZ(buf: []const u8) []const u8 {
    return std.mem.sliceTo(buf, 0);
}
pub fn setZ(buf: []u8, s: []const u8) void {
    if (buf.len == 0) return;
    const n = @min(s.len, buf.len - 1);
    @memcpy(buf[0..n], s[0..n]);
    buf[n] = 0;
}
pub fn toneColor(t: *const Tokens, k: style.Tone) Color {
    return switch (k) {
        .neutral => t.colors.muted_foreground,
        .info => t.colors.info,
        .success => t.colors.success,
        .warning => t.colors.warning,
        .destructive => t.colors.@"error",
    };
}
/// Fixed-size formatting into a stack buffer (no allocation per frame).
pub fn fmt(buf: []u8, comptime f: []const u8, args: anytype) []const u8 {
    return std.fmt.bufPrint(buf, f, args) catch buf[0..0];
}

// --- Icons -----------------------------------------------------------------------------
// Vector bytes come from `t.icons` (the icon port injected at the composition root);
// without a provider every icon degrades to its Latin-1 fallback text.
const icon_port = @import("../core/icon.zig");
pub const IconId = icon_port.IconId;
pub const IconSize = icon_port.Size;
pub const IconTone = icon_port.Tone;

fn iconColor(t: *const Tokens, c: Color) dvui.ColorOrGradient {
    return dc(t, c);
}

/// Decorative icon (hidden from the accessible tree; pair it with visible text).
pub fn icon(src: Src, t: *const Tokens, id: usize, which: IconId, size: IconSize, c: Color, in_row: bool) void {
    if (t.icons.bytes(which)) |bytes| {
        var o = opts(t, id, .{ .min_w = size.px(), .min_h = size.px(), .in_row = in_row });
        o.label = null;
        dvui.icon(src, which.name(), bytes, .{ .stroke_color = iconColor(t, c), .fill_color = iconColor(t, c) }, o);
    } else text(src, t, id, which.fallback(), c, .body, in_row);
}

/// Icon-only button. `label` is the accessible name (and tooltip text); it must not be empty.
pub fn iconButton(src: Src, t: *const Tokens, id: usize, which: IconId, label: []const u8, c: Color, in_row: bool) bool {
    std.debug.assert(std.mem.trim(u8, label, " ").len > 0);
    if (t.icons.bytes(which)) |bytes| {
        var o = opts(t, id, .{ .radius = t.radius.sm, .pad = Pad.all(4), .in_row = in_row });
        o.label = .{ .text = label };
        return dvui.buttonIcon(src, label, bytes, .{}, .{ .stroke_color = iconColor(t, c), .fill_color = iconColor(t, c) }, o);
    }
    return ghost(src, t, id, which.fallback(), c, in_row);
}

/// Disclosure chevron used by accordion, collapsible, tree rows and AI panels.
pub fn chevron(src: Src, t: *const Tokens, id: usize, open: bool, label: []const u8) bool {
    return iconButton(src, t, id, if (open) .chevron_down else .chevron_right, label, t.colors.muted_foreground, true);
}

/// Icon button for dynamic TinyVG bytes (icon browsers, pickers). `label` is required.
pub fn iconButtonBytes(src: Src, t: *const Tokens, id: usize, name: []const u8, bytes: []const u8, label: []const u8, c: Color, size: IconSize) bool {
    std.debug.assert(std.mem.trim(u8, label, " ").len > 0);
    var o = opts(t, id, .{ .radius = t.radius.sm, .pad = Pad.all(6), .min_w = size.px(), .min_h = size.px() });
    o.label = .{ .text = label };
    return dvui.buttonIcon(src, name, bytes, .{}, .{ .stroke_color = iconColor(t, c), .fill_color = iconColor(t, c) }, o);
}

/// Pointer position relative to `b` when hovering it (chart tooltips, hit-testing).
pub fn localMouse(b: *Box) ?struct { x: f32, y: f32 } {
    const r = rectOf(b);
    const m = dvui.currentWindow().mouse_pt;
    if (!r.intersect(dvui.clipGet()).contains(m)) return null;
    return .{ .x = m.x - r.x, .y = m.y - r.y };
}
