//! DVUI feedback: Alert, Toast viewport, Progress (determinate + indeterminate), Skeleton, Spinner,
//! Empty. Also keeps the original F10 entry points (`alertBox`, `progressBar`, `skeletonLines`,
//! `spinner`) with their signatures, now built on the same kernel.
const std = @import("std");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const alert_m = @import("../components/feedback/alert.zig");
const toast_m = @import("../components/feedback/toast.zig");
const progress_m = @import("../components/feedback/progress.zig");
const skeleton_m = @import("../components/feedback/skeleton.zig");
const spinner_m = @import("../components/feedback/spinner.zig");
const empty_m = @import("../components/data_display/empty.zig");
const actions = @import("actions.zig");
const Src = ui.Src;

fn iconBadge(t: *const Tokens, id: usize, glyph: []const u8, c: Color) void {
    var b = ui.row(@src(), t, id, .{ .border = c, .bw = ui.Pad.all(1.5), .radius = 9, .min_w = 10, .min_h = 14, .pad = ui.Pad.xy(4, 0), .in_row = true });
    defer b.deinit();
    ui.text(@src(), t, 0, glyph, c, .body, true);
}
fn alertGlyph(v: alert_m.Variant) []const u8 {
    return switch (alert_m.icon(v)[0]) {
        'i' => "i",
        't' => "!",
        'c' => if (v == .success) "v" else "!",
        else => "i",
    };
}

// ------------------------------------------------------------------ Alert
/// Returns false once dismissed (`state` is caller-owned).
pub fn alert(src: Src, t: *const Tokens, id: usize, state: *alert_m.State, o: alert_m.Options, title: []const u8, body: []const u8) bool {
    if (state.dismissed) return false;
    const p = ui.resolve(t, alert_m.paint(t, o.variant));
    var box = ui.row(src, t, id, .{ .expand = .horizontal, .fill = t.colors.card, .border = if (o.variant == .default) t.colors.border else ui.dim(t, p.text, 0.55), .radius = t.radius.lg, .pad = ui.Pad.xy(12, 9), .margin = .{ .b = 6 } });
    defer box.deinit();
    iconBadge(t, 0, alertGlyph(o.variant), p.text);
    {
        var c = ui.col(@src(), t, 1, .{ .expand = .horizontal, .pad = ui.Pad.xy(8, 0) });
        defer c.deinit();
        ui.text(@src(), t, 0, title, if (o.variant == .default) t.colors.foreground else p.text, .body, false);
        if (body.len > 0) ui.muted(@src(), t, 1, body, false);
    }
    if (o.dismissible and ui.iconButton(@src(), t, 2, .x, "Dismiss", t.colors.muted_foreground, true)) state.dismiss(o);
    return !state.dismissed;
}

// ------------------------------------------------------------------ Toast
/// Toast stack (newest last). Advances the model with `now_ms` (auto-dismiss, pause), draws action and
/// dismiss buttons. Returns the id whose action was clicked.
pub fn toaster(src: Src, t: *const Tokens, id: usize, s: anytype, now_ms: u64) ?u32 {
    s.tick(now_ms);
    const items = s.visible();
    if (items.len == 0) return null;
    var c = ui.col(src, t, id, .{ .pad = .{} });
    defer c.deinit();
    var acted: ?u32 = null;
    var dismiss: ?u32 = null;
    for (items, 0..) |toast, i| {
        const tone = ui.toneColor(t, toast_m.tone(toast.kind));
        var r = ui.row(@src(), t, i, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 3, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.xy(10, 7), .min_w = 300, .margin = .{ .t = 4 } });
        defer r.deinit();
        if (toast.kind == .loading) actions.spinnerDots(@src(), t, 0, t.colors.muted_foreground, 5, now_ms) else ui.dot(@src(), t, 0, tone, 8, true);
        {
            var col = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(8, 0), .in_row = true });
            defer col.deinit();
            ui.text(@src(), t, 0, toast.title, t.colors.popover_foreground, .body, false);
            if (toast.description.len > 0) ui.muted(@src(), t, 1, toast.description, false);
        }
        ui.spacer(@src(), t, 2, .horizontal);
        if (toast.action) |a| if (actions.button(@src(), t, 3, a, .{ .variant = .outline, .size = .sm }, true)) {
            acted = toast.id;
        };
        if (ui.iconButton(@src(), t, 4, .x, "Dismiss notification", t.colors.muted_foreground, true)) dismiss = toast.id;
    }
    if (dismiss) |d| _ = s.dismiss(d);
    ui.refresh(); // keep frames coming so timers expire
    return acted;
}

// ------------------------------------------------------------------ Progress / Skeleton / Spinner
/// Determinate when `state.value` is set, otherwise an indeterminate sweep driven by `now_ms`.
pub fn progress(src: Src, t: *const Tokens, id: usize, state: *progress_m.State, width: f32, show_label: bool, now_ms: u64) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    {
        var track = ui.row(@src(), t, 0, .{ .fill = t.colors.secondary, .radius = 4, .min_w = width, .min_h = 8, .pad = .{}, .in_row = true });
        defer track.deinit();
        if (state.value) |_| {
            state.advance(16_000);
            const f = std.math.clamp(state.shown.value(), 0, 1);
            if (f > 0) ui.rect(@src(), t, 0, .{ .fill = t.colors.primary, .radius = 4, .min_w = width * f, .min_h = 8 });
        } else {
            const x = progress_m.State.sweep(now_ms);
            ui.gap(@src(), t, 1, width * 0.7 * std.math.clamp(x, 0, 1), 1);
            ui.rect(@src(), t, 2, .{ .fill = t.colors.primary, .radius = 4, .min_w = width * 0.3, .min_h = 8 });
            ui.refresh();
        }
    }
    if (show_label) {
        var lb: [16]u8 = undefined;
        ui.muted(@src(), t, 1, state.label(&lb), true);
    }
}
pub const SkeletonShape = skeleton_m.Shape;
pub fn skeleton(src: Src, t: *const Tokens, id: usize, shape: SkeletonShape, w: f32, h: f32, now_ms: u64) void {
    const c = skeleton_m.pulse(t, now_ms);
    ui.rect(src, t, id, .{ .fill = c, .radius = if (shape == .circle) h / 2 else 6, .min_w = if (shape == .circle) h else w, .min_h = h, .margin = .{ .b = 6 } });
}
/// Vector-free spinner: rotating highlight over 8 dots on a ring-like row (no font glyphs).
pub fn spinnerArc(src: Src, t: *const Tokens, id: usize, size: spinner_m.Size, now_ms: u64) void {
    const d = spinner_m.diameter(t, size);
    actions.spinnerDots(src, t, id, t.colors.foreground, @max(4, d / 4), now_ms);
}
pub const EmptyOptions = empty_m.Options;
/// Empty state with a vector-free icon tile, title, description and optional CTA.
pub fn empty(src: Src, t: *const Tokens, id: usize, o: EmptyOptions, action: ?[]const u8) bool {
    var c = ui.col(src, t, id, .{ .expand = .horizontal, .pad = ui.Pad.all(24), .border = if (o.bordered) t.colors.border else null, .radius = t.radius.lg });
    defer c.deinit();
    if (o.media != .none) {
        var tile = ui.row(@src(), t, 0, .{ .fill = t.colors.muted, .radius = t.radius.lg, .min_w = 40, .min_h = 40, .pad = ui.Pad.all(12) });
        defer tile.deinit();
        ui.rect(@src(), t, 0, .{ .border = t.colors.muted_foreground, .bw = ui.Pad.all(2), .radius = 3, .min_w = 14, .min_h = 12 });
    }
    ui.text(@src(), t, 1, o.title, t.colors.foreground, .heading, false);
    if (o.description.len > 0) ui.muted(@src(), t, 2, o.description, false);
    if (action) |a| return actions.button(@src(), t, 3, a, .{}, false);
    return false;
}

// ------------------------------------------------------------------ F10 compatibility entry points
pub fn alertBox(src: Src, state: *alert_m.State, o: alert_m.Options, title: []const u8, body: []const u8, t: *const Tokens) bool {
    return alert(src, t, 0, state, o, title, body);
}
pub fn progressBar(src: Src, fraction: f32, width: f32, t: *const Tokens) void {
    const f: f32 = if (std.math.isNan(fraction)) 0 else std.math.clamp(fraction, 0, 1);
    var track = ui.row(src, t, 0, .{ .fill = t.colors.secondary, .radius = 4, .min_w = width, .min_h = 6, .pad = .{} });
    defer track.deinit();
    if (f > 0) ui.rect(@src(), t, 0, .{ .fill = t.colors.primary, .radius = 4, .min_w = width * f, .min_h = 6 });
}
pub fn skeletonLines(src: Src, lines: usize, width: f32, now_ms: u64, t: *const Tokens) void {
    var c = ui.col(src, t, 0, .{ .pad = .{} });
    defer c.deinit();
    for (0..lines) |i| ui.rect(@src(), t, i, .{ .fill = skeleton_m.pulse(t, now_ms), .radius = 4, .min_w = skeleton_m.lineWidth(i, lines, width), .min_h = 10, .margin = .{ .b = 6 } });
}
pub fn spinner(src: Src, label: []const u8, now_ms: u64, t: *const Tokens) void {
    var r = ui.row(src, t, 0, .{ .pad = .{} });
    defer r.deinit();
    actions.spinnerDots(@src(), t, 0, t.colors.muted_foreground, 5, now_ms);
    ui.muted(@src(), t, 1, label, true);
}
pub const ProgressState = progress_m.State;
