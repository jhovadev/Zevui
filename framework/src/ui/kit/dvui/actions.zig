//! DVUI actions: Button (6 variants, 5 sizes, loading, disabled, full width), Button Group (attached),
//! Toggle, Toggle Group (single/multiple) and Kbd. Each binds to its pure model.
const std = @import("std");
const ui = @import("ui.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const style = @import("../core/style.zig");
const button_m = @import("../components/actions/button.zig");
const group_m = @import("../components/actions/button_group.zig");
const toggle_m = @import("../components/actions/toggle.zig");
const tgroup_m = @import("../components/actions/toggle_group.zig");
const kbd_m = @import("../components/actions/kbd.zig");
const spinner_m = @import("../components/feedback/spinner.zig");

pub const ButtonOptions = button_m.Options;
const Src = ui.Src;

fn btnStyle(t: *const Tokens, o: ButtonOptions, s: button_m.Spec, in_row: bool) ui.Btn {
    const p = ui.resolve(t, s.paint);
    const icon_only = o.size == .icon or o.size == .icon_sm;
    return .{
        .fill = if (o.variant == .ghost or o.variant == .link) null else p.fill,
        .text = p.text,
        .border = if (o.variant == .outline) (p.border orelse t.colors.input) else null,
        .radius = s.radius,
        .pad = if (icon_only) ui.Pad.all(4) else ui.Pad.xy(s.pad_x, 4),
        .min_w = if (icon_only) s.height - 8 else 0,
        .min_h = s.height - 10,
        .expand = if (o.full_width) .horizontal else .none,
        .in_row = in_row,
    };
}

/// Returns true on click. Disabled/loading buttons are drawn inert with blended opacity.
pub fn button(src: Src, t: *const Tokens, id: usize, label: []const u8, o: ButtonOptions, in_row: bool) bool {
    const s = button_m.spec(t, o, .{});
    var b = btnStyle(t, o, s, in_row);
    if (!s.interactive) {
        var box = ui.row(src, t, id, .{ .fill = b.fill, .border = b.border, .radius = b.radius, .pad = b.pad, .min_h = b.min_h, .expand = b.expand, .in_row = in_row });
        defer box.deinit();
        if (o.loading) spinnerDots(@src(), t, 0, b.text, 6, 0);
        ui.text(@src(), t, 0, label, b.text, .body, true);
        return false;
    }
    if (o.variant == .link) b.text = t.colors.primary;
    return ui.button(src, t, id, label, b);
}

/// Three-dot vector-free spinner (rounded boxes whose opacity follows the model's phase).
pub fn spinnerDots(src: Src, t: *const Tokens, id: usize, c: anytype, d: f32, now_ms: u64) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    for (0..3) |i| ui.dot(@src(), t, i, ui.dim(t, c, spinner_m.dotAlpha(i, now_ms)), d, true);
}

/// Button Group: attached buttons sharing hairline borders; returns the clicked index.
pub fn buttonGroup(src: Src, t: *const Tokens, id: usize, labels: []const []const u8, active: ?usize, o: ButtonOptions) ?usize {
    var r = ui.row(src, t, id, .{ .border = t.colors.input, .radius = t.radius.md, .pad = .{} });
    defer r.deinit();
    var clicked: ?usize = null;
    for (labels, 0..) |l, i| {
        if (i > 0) ui.vline(@src(), t, i, t.colors.input, button_m.spec(t, o, .{}).height - 2);
        const on = active != null and active.? == i;
        const s = button_m.spec(t, .{ .variant = if (on) .secondary else .ghost, .size = o.size, .disabled = o.disabled }, .{});
        _ = group_m.position(i, labels.len); // corners are owned by the outer rounded border
        if (!s.interactive) {
            ui.text(@src(), t, i, l, ui.resolve(t, s.paint).text, .body, true);
        } else if (ui.button(@src(), t, i, l, .{
            .fill = if (on) t.colors.secondary else null,
            .text = t.colors.foreground,
            .radius = 0,
            .pad = ui.Pad.xy(s.pad_x, 4),
            .min_h = s.height - 10,
        })) clicked = i;
    }
    return clicked;
}

pub fn toggle(src: Src, t: *const Tokens, id: usize, state: *toggle_m.State, label: []const u8, o: toggle_m.Options) bool {
    const p = ui.resolve(t, toggle_m.paint(t, o, state.*, .{}));
    const h = style.height(t, o.size);
    if (o.disabled) {
        ui.text(src, t, id, label, p.text, .body, true);
        return false;
    }
    if (ui.button(src, t, id, label, .{
        .fill = if (state.pressed) p.fill else null,
        .text = p.text,
        .border = if (o.variant == .outline) t.colors.input else null,
        .radius = t.radius.md,
        .pad = ui.Pad.xy(t.metrics.pad_x, 4),
        .min_h = h - 10,
    })) return toggle_m.activate(state, o);
    return false;
}

pub fn toggleGroup(src: Src, t: *const Tokens, id: usize, state: *tgroup_m.State, mode: tgroup_m.Mode, labels: []const []const u8, disabled: ?[]const bool) bool {
    var r = ui.row(src, t, id, .{ .fill = t.colors.muted, .radius = t.radius.md, .pad = ui.Pad.all(2) });
    defer r.deinit();
    var changed = false;
    for (labels, 0..) |l, i| {
        const on = state.isOn(i);
        const off = if (disabled) |d| i < d.len and d[i] else false;
        if (off) {
            ui.text(@src(), t, i, l, ui.dim(t, t.colors.muted_foreground, 0.5), .body, true);
            continue;
        }
        if (ui.button(@src(), t, i, l, .{
            .fill = if (on) t.colors.background else null,
            .text = if (on) t.colors.foreground else t.colors.muted_foreground,
            .border = if (on) t.colors.border else null,
            .radius = t.radius.sm,
            .pad = ui.Pad.xy(10, 3),
        })) {
            state.activate(mode, i, labels.len, disabled);
            changed = true;
        }
    }
    return changed;
}

/// Keyboard shortcut chip; ASCII on every platform (the bundled font has no Mac glyphs).
pub fn kbd(src: Src, t: *const Tokens, id: usize, spec: []const u8, platform: kbd_m.Platform) void {
    var buf: [48]u8 = undefined;
    const s = if (kbd_m.parse(spec)) |sc| kbd_m.format(sc, platform, &buf) else spec;
    var b = ui.row(src, t, id, .{ .fill = t.colors.muted, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = 4, .pad = ui.Pad.xy(5, 1) });
    defer b.deinit();
    ui.text(@src(), t, 0, s, t.colors.muted_foreground, .body, true);
}
