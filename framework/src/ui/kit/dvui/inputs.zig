//! DVUI forms & inputs: Input, Textarea, Input Group, Input OTP, Label, Field, Checkbox (tri-state),
//! Switch, Radio Group, Slider, Select, Native Select, Combobox, Date Picker, Questionnaire.
//! Text widgets edit a caller-owned NUL-terminated buffer and mirror it into the pure model.
//! Popups (Select/Combobox/Date Picker) open as an attached panel directly below the trigger.
const std = @import("std");
const dvui = @import("dvui");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const input_m = @import("../components/forms/input.zig");
const textarea_m = @import("../components/forms/textarea.zig");
const otp_m = @import("../components/forms/input_otp.zig");
const label_m = @import("../components/forms/label.zig");
const field_m = @import("../components/forms/field.zig");
const checkbox_m = @import("../components/forms/checkbox.zig");
const switch_m = @import("../components/forms/switch.zig");
const radio_m = @import("../components/forms/radio_group.zig");
const slider_m = @import("../components/forms/slider.zig");
const select_m = @import("../components/forms/select.zig");
const nselect_m = @import("../components/forms/native_select.zig");
const quest_m = @import("../components/forms/questionnaire.zig");
const picker_m = @import("../components/forms/date_picker.zig");
const cal_m = @import("../components/data_display/calendar.zig");
const data = @import("data.zig");
const actions = @import("actions.zig");
const Src = ui.Src;

fn panelBegin(src: Src, t: *const Tokens, id: usize, min_w: f32) ui.Box {
    // Popover surface: popover color, hairline border, heavier bottom edge as elevation.
    return ui.col(src, t, id, .{ .fill = t.colors.popover, .border = t.colors.border, .bw = .{ .l = 1, .t = 1, .r = 1, .b = 2 }, .radius = t.radius.md, .pad = ui.Pad.all(4), .min_w = min_w, .margin = .{ .t = 4 } });
}
fn triggerLabel(buf: []u8, s: []const u8) []const u8 {
    return ui.fmt(buf, "{s}   v", .{s});
}

// ------------------------------------------------------------------ Label / Input / Textarea
pub fn label(src: Src, t: *const Tokens, id: usize, o: label_m.Options, invalid: bool) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    const c = if (invalid) t.colors.destructive else ui.flat(t, label_m.color(t, o));
    ui.text(@src(), t, 0, o.text, c, .body, true);
    if (o.required) ui.text(@src(), t, 1, " *", label_m.requiredColor(t), .body, true);
    if (o.optional_hint) ui.muted(@src(), t, 2, " (optional)", true);
}

/// `edit` is the DVUI edit buffer (caller-owned, NUL-terminated); `state` is `input.State(N)`.
pub fn input(src: Src, t: *const Tokens, id: usize, edit: []u8, state: anytype, o: input_m.Options, invalid: bool) bool {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    if (o.disabled or o.readonly) {
        var b = ui.row(@src(), t, 0, .{ .fill = t.colors.muted, .border = t.colors.input, .radius = t.radius.md, .pad = ui.Pad.xy(8, 6), .min_w = 220, .in_row = true });
        defer b.deinit();
        var db: [128]u8 = undefined;
        const shown = state.display(o, &db);
        ui.text(@src(), t, 0, if (shown.len > 0) shown else o.placeholder, ui.dim(t, t.colors.muted_foreground, if (o.disabled) 0.6 else 1), .body, true);
        return false;
    }
    if (o.type == .number and actions.button(@src(), t, 1, "-", .{ .variant = .outline, .size = .icon_sm, .aria_label = "Decrement" }, true)) {
        state.stepBy(o, -1);
        ui.setZ(edit, state.text());
    }
    const changed = ui.entry(@src(), t, 2, edit, .{ .placeholder = o.placeholder, .password = o.type == .password and !state.revealed, .invalid = invalid, .in_row = true });
    if (changed) {
        state.buf.setText(ui.sliceZ(edit));
        state.dirty = true;
    }
    if (o.type == .number and actions.button(@src(), t, 3, "+", .{ .variant = .outline, .size = .icon_sm, .aria_label = "Increment" }, true)) {
        state.stepBy(o, 1);
        ui.setZ(edit, state.text());
    }
    if (o.type == .password and ui.iconButton(@src(), t, 4, if (state.revealed) .eye_off else .eye, if (state.revealed) "Hide password" else "Show password", t.colors.muted_foreground, true)) state.revealed = !state.revealed;
    if (state.showClear(o) and ui.iconButton(@src(), t, 5, .x, "Clear", t.colors.muted_foreground, true)) {
        state.clear();
        ui.setZ(edit, "");
    }
    return changed;
}

pub fn textarea(src: Src, t: *const Tokens, id: usize, edit: []u8, state: anytype, o: textarea_m.Options, width: f32) bool {
    var c = ui.col(src, t, id, .{ .pad = .{} });
    defer c.deinit();
    const Model = @TypeOf(state.*);
    const rows = Model.rows(o, state.lines());
    const h = @as(f32, @floatFromInt(rows)) * t.type.body.line_height + 8;
    const changed = ui.entry(@src(), t, 0, edit, .{ .multiline = true, .width = width, .height = h, .placeholder = "Type your message..." });
    if (changed) state.buf.setText(ui.sliceZ(edit));
    var cb: [32]u8 = undefined;
    if (state.counter(o, &cb)) |s| ui.muted(@src(), t, 1, s, false);
    return changed;
}

pub const Addon = union(enum) { text: []const u8, button: []const u8, kbd: []const u8, spinner };
/// Input Group: one bordered control with leading/trailing addons. Returns true if a button addon was clicked.
pub fn inputGroup(src: Src, t: *const Tokens, id: usize, edit: []u8, leading: []const Addon, trailing: []const Addon, placeholder: []const u8, now_ms: u64) bool {
    var r = ui.row(src, t, id, .{ .border = t.colors.input, .radius = t.radius.md, .pad = ui.Pad.xy(4, 0), .fill = t.colors.background });
    defer r.deinit();
    var clicked = false;
    for (leading, 0..) |a, i| clicked = addon(t, i, a, now_ms) or clicked;
    var w = dvui.textEntry(@src(), .{ .text = .{ .buffer = edit }, .placeholder = placeholder }, ui.opts(t, 50, .{ .min_w = 180, .min_h = @max(t.metrics.control_h - 10, 18), .pad = ui.Pad.xy(6, 5), .text = t.colors.foreground, .in_row = true }));
    w.deinit();
    for (trailing, 0..) |a, i| clicked = addon(t, 100 + i, a, now_ms) or clicked;
    return clicked;
}
fn addon(t: *const Tokens, i: usize, a: Addon, now_ms: u64) bool {
    switch (a) {
        .text => |s| ui.muted(@src(), t, i, s, true),
        .button => |s| return actions.button(@src(), t, i, s, .{ .variant = .secondary, .size = .sm }, true),
        .kbd => |s| actions.kbd(@src(), t, i, s, .windows),
        .spinner => actions.spinnerDots(@src(), t, i, t.colors.muted_foreground, 5, now_ms),
    }
    return false;
}

/// Input OTP: N slots rendered from the model; typing or pasting into the entry distributes characters
/// through `paste()` (auto-advance), and deleting re-flows (backspace navigation).
pub fn inputOtp(src: Src, t: *const Tokens, id: usize, edit: []u8, otp: anytype) bool {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var changed = false;
    {
        var r = ui.row(@src(), t, 0, .{});
        defer r.deinit();
        for (otp.slots, 0..) |ch, i| {
            const active = i == otp.active and !otp.complete();
            var b = ui.row(@src(), t, i, .{ .border = if (active) t.colors.ring else t.colors.input, .bw = ui.Pad.all(if (active) 2 else 1), .radius = t.radius.md, .min_w = 18, .min_h = 22, .pad = ui.Pad.xy(8, 5), .fill = t.colors.background, .in_row = true });
            const one = [1]u8{if (ch == 0) ' ' else ch};
            ui.text(@src(), t, 0, &one, t.colors.foreground, .heading, true);
            b.deinit();
            if (otp.separatorAfter(i)) ui.text(@src(), t, 100 + i, "-", t.colors.muted_foreground, .body, true);
        }
    }
    if (ui.entry(@src(), t, 1, edit, .{ .placeholder = "Type or paste the code", .width = 200 })) {
        otp.reset();
        _ = otp.paste(ui.sliceZ(edit));
        changed = true;
    }
    return changed;
}

// ------------------------------------------------------------------ Field
pub const FieldOptions = struct {
    label: []const u8,
    description: []const u8 = "",
    placeholder: []const u8 = "",
    password: bool = false,
    required: bool = false,
    rules: []const field_m.Rule = &.{},
    width: f32 = 240,
};
pub fn field(src: Src, t: *const Tokens, id: usize, edit: []u8, state: *field_m.State, o: FieldOptions) bool {
    var c = ui.col(src, t, id, .{ .margin = .{ .b = 6 } });
    defer c.deinit();
    const invalid = state.showError();
    label(@src(), t, 0, .{ .text = o.label, .required = o.required }, invalid);
    const edited = ui.entry(@src(), t, 1, edit, .{ .placeholder = o.placeholder, .password = o.password, .invalid = invalid, .width = o.width });
    if (edited) state.change(o.rules, ui.sliceZ(edit));
    if (state.showError()) {
        if (state.err) |e| ui.text(@src(), t, 2, e.message, t.colors.destructive, .body, false);
    } else if (o.description.len > 0) ui.muted(@src(), t, 3, o.description, false);
    return edited;
}

// ------------------------------------------------------------------ Checkbox / Switch / Radio
/// Tri-state checkbox: DVUI's own checkbox draws the vector check; indeterminate is a bordered box
/// with a bar. Returns true when toggled.
pub fn checkbox(src: Src, t: *const Tokens, id: usize, v: *checkbox_m.Value, text: []const u8, description: []const u8, disabled: bool) bool {
    var c = ui.col(src, t, id, .{ .pad = .{} });
    defer c.deinit();
    var changed = false;
    if (disabled or v.* == .indeterminate) {
        var r = ui.row(@src(), t, 0, .{});
        defer r.deinit();
        {
            var b = ui.row(@src(), t, 0, .{ .border = if (disabled) ui.dim(t, t.colors.input, 0.5) else t.colors.primary, .fill = if (v.* == .indeterminate) t.colors.primary else null, .radius = 3, .min_w = t.metrics.checkbox, .min_h = t.metrics.checkbox, .pad = ui.Pad.xy(2, 0), .in_row = true });
            defer b.deinit();
            if (v.* == .indeterminate) ui.rect(@src(), t, 0, .{ .fill = t.colors.primary_foreground, .min_w = t.metrics.checkbox - 6, .min_h = 2, .in_row = true });
            if (v.* == .checked) ui.rect(@src(), t, 1, .{ .fill = ui.dim(t, t.colors.primary, 0.5), .min_w = t.metrics.checkbox - 6, .min_h = t.metrics.checkbox - 6, .radius = 2, .in_row = true });
        }
        if (disabled) {
            ui.text(@src(), t, 1, text, ui.dim(t, t.colors.foreground, 0.5), .body, true);
        } else if (ui.ghost(@src(), t, 1, text, t.colors.foreground, true)) {
            v.* = checkbox_m.toggle(v.*);
            changed = true;
        }
    } else {
        var on = v.* == .checked;
        if (dvui.checkbox(@src(), &on, text, ui.opts(t, 1, .{ .text = t.colors.foreground }))) {
            v.* = if (on) .checked else .unchecked;
            changed = true;
        }
    }
    if (description.len > 0) ui.muted(@src(), t, 2, description, false);
    return changed;
}

/// Switch: pill track with a round thumb that slides to the trailing side when on.
/// The label (and the track's "On/Off" hit target) toggles it.
pub fn switchControl(src: Src, t: *const Tokens, id: usize, state: *switch_m.State, text: []const u8, disabled: bool) bool {
    var r = ui.row(src, t, id, .{});
    defer r.deinit();
    const k: f32 = if (disabled) 0.5 else 1;
    const on = state.on;
    {
        const w = t.metrics.switch_w;
        const h = t.metrics.switch_h;
        var track = ui.row(@src(), t, 0, .{ .fill = ui.dim(t, if (on) t.colors.primary else t.colors.input, k), .radius = h / 2, .min_w = w, .min_h = h, .pad = ui.Pad.all(2), .in_row = true });
        defer track.deinit();
        if (on) ui.gap(@src(), t, 0, w - h, 1);
        ui.dot(@src(), t, 1, ui.dim(t, if (on) t.colors.primary_foreground else t.colors.background, k), h - 4, true);
    }
    var changed = false;
    if (disabled) {
        ui.text(@src(), t, 1, text, ui.dim(t, t.colors.foreground, 0.5), .body, true);
    } else if (ui.ghost(@src(), t, 1, text, t.colors.foreground, true)) changed = state.toggle(false);
    return changed;
}

pub fn radioGroup(src: Src, t: *const Tokens, id: usize, state: *radio_m.State, options: []const []const u8, disabled: ?[]const bool) bool {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var changed = false;
    for (options, 0..) |text, i| {
        const sel = state.selected != null and state.selected.? == i;
        const off = if (disabled) |d| i < d.len and d[i] else false;
        var r = ui.row(@src(), t, i, .{});
        defer r.deinit();
        const d = t.metrics.checkbox;
        {
            var ring = ui.row(@src(), t, 0, .{ .border = ui.dim(t, if (sel) t.colors.primary else t.colors.input, if (off) 0.5 else 1), .radius = d / 2, .min_w = d, .min_h = d, .pad = ui.Pad.all(3), .in_row = true });
            defer ring.deinit();
            if (sel) ui.dot(@src(), t, 0, t.colors.primary, d - 6, true);
        }
        if (off) {
            ui.text(@src(), t, 1, text, ui.dim(t, t.colors.foreground, 0.5), .body, true);
        } else if (ui.ghost(@src(), t, 1, text, t.colors.foreground, true)) changed = state.select(i, disabled) or changed;
    }
    return changed;
}

// ------------------------------------------------------------------ Slider
/// Slider: the track is a run of hit segments (click to jump), the filled part uses the primary color
/// and the thumb is a round handle; `-`/`+` step by `step`. `state` is `slider.State(1)`.
pub fn slider(src: Src, t: *const Tokens, id: usize, state: anytype, o: slider_m.Options, width: f32) bool {
    var r = ui.row(src, t, id, .{});
    defer r.deinit();
    const before = state.values[0];
    if (!o.disabled and ui.iconButton(@src(), t, 0, .minus, "Decrease", t.colors.muted_foreground, true)) state.key(o, 0, .dec);
    {
        const n: usize = 24;
        const seg = width / @as(f32, @floatFromInt(n));
        const f = state.fraction(o, 0);
        const thumb_at: usize = @min(n - 1, @as(usize, @intFromFloat(@round(f * @as(f32, @floatFromInt(n - 1))))));
        var track = ui.row(@src(), t, 1, .{ .pad = .{}, .in_row = true });
        defer track.deinit();
        for (0..n) |i| {
            const filled = i <= thumb_at;
            if (i == thumb_at) {
                ui.dot(@src(), t, 1000, if (o.disabled) t.colors.muted_foreground else t.colors.background, t.metrics.slider_thumb, true);
                continue;
            }
            const c = ui.dim(t, if (filled) t.colors.primary else t.colors.secondary, if (o.disabled) 0.5 else 1);
            if (o.disabled) {
                ui.rect(@src(), t, i, .{ .fill = c, .min_w = seg, .min_h = t.metrics.slider_track, .in_row = true });
            } else if (ui.button(@src(), t, i, "", .{ .fill = c, .text = c, .radius = 0, .pad = .{}, .min_w = seg, .min_h = t.metrics.slider_track })) {
                const v = o.min + (o.max - o.min) * @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(n - 1));
                state.set(o, 0, v);
            }
        }
    }
    if (!o.disabled and ui.iconButton(@src(), t, 2, .plus, "Increase", t.colors.muted_foreground, true)) state.key(o, 0, .inc);
    var vb: [16]u8 = undefined;
    ui.muted(@src(), t, 3, ui.fmt(&vb, "{d}", .{state.values[0]}), true);
    return state.values[0] != before;
}

// ------------------------------------------------------------------ Select / Native Select / Combobox
pub fn select(src: Src, t: *const Tokens, id: usize, state: *select_m.State, options: []const select_m.Option, placeholder: []const u8, width: f32) bool {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var lb: [96]u8 = undefined;
    const cur = if (state.selected) |s| options[s].label else placeholder;
    if (ui.button(@src(), t, 0, triggerLabel(&lb, cur), .{ .fill = t.colors.background, .text = if (state.selected == null) t.colors.muted_foreground else t.colors.foreground, .border = t.colors.input, .radius = t.radius.md, .min_w = width - 20, .in_row = false })) {
        if (state.open) state.close() else state.openList();
    }
    if (!state.open) return false;
    var p = panelBegin(@src(), t, 1, width);
    defer p.deinit();
    var changed = false;
    var last_group: []const u8 = "";
    for (options, 0..) |opt, i| {
        if (opt.group.len > 0 and !std.mem.eql(u8, opt.group, last_group)) {
            ui.text(@src(), t, 500 + i, opt.group, t.colors.muted_foreground, .body, false);
            last_group = opt.group;
        }
        var r = ui.row(@src(), t, i, .{ .expand = .horizontal, .radius = t.radius.sm, .fill = if (state.selected == i) t.colors.accent else null, .pad = ui.Pad.xy(4, 0) });
        defer r.deinit();
        ui.rect(@src(), t, 0, .{ .fill = if (state.selected == i) t.colors.primary else null, .radius = 2, .min_w = 6, .min_h = 6, .in_row = true, .margin = ui.Pad.xy(4, 0) });
        if (opt.disabled) {
            ui.text(@src(), t, 1, opt.label, ui.dim(t, t.colors.foreground, 0.45), .body, true);
        } else if (ui.ghost(@src(), t, 1, opt.label, t.colors.popover_foreground, true)) {
            state.selected = i;
            state.close();
            changed = true;
        }
    }
    return changed;
}

/// Compact native-style selector that cycles values with `<`/`>` (no popup).
pub fn nativeSelect(src: Src, t: *const Tokens, id: usize, state: *nselect_m.State, options: []const nselect_m.Option, placeholder: []const u8) bool {
    var r = ui.row(src, t, id, .{ .border = t.colors.input, .radius = t.radius.md, .pad = ui.Pad.xy(4, 0), .fill = t.colors.background });
    defer r.deinit();
    const before = state.selected;
    if (ui.iconButton(@src(), t, 0, .chevron_left, "Previous option", t.colors.muted_foreground, true)) state.cycle(options, -1);
    var b = ui.row(@src(), t, 1, .{ .min_w = 120, .pad = ui.Pad.xy(6, 4), .in_row = true });
    ui.text(@src(), t, 0, state.selectedLabel(options, placeholder), t.colors.foreground, .body, true);
    b.deinit();
    if (ui.iconButton(@src(), t, 2, .chevron_right, "Next option", t.colors.muted_foreground, true)) state.cycle(options, 1);
    return !std.meta.eql(before, state.selected);
}

/// Searchable select over a `Combobox(N)` model with fuzzy matching. `edit` is the search buffer.
pub fn combobox(src: Src, t: *const Tokens, id: usize, edit: []u8, cb: anytype, labels: []const []const u8, placeholder: []const u8, width: f32) bool {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var lb: [96]u8 = undefined;
    const cur = if (cb.selected) |s| labels[s] else placeholder;
    if (ui.button(@src(), t, 0, triggerLabel(&lb, cur), .{ .fill = t.colors.background, .text = if (cb.selected == null) t.colors.muted_foreground else t.colors.foreground, .border = t.colors.input, .radius = t.radius.md, .min_w = width - 20, .in_row = false })) {
        cb.open = !cb.open;
        if (cb.open) cb.filter(labels);
    }
    if (!cb.open) return false;
    var p = panelBegin(@src(), t, 1, width);
    defer p.deinit();
    if (ui.entry(@src(), t, 0, edit, .{ .placeholder = "Search...", .width = width - 30 })) {
        cb.query.setText(ui.sliceZ(edit));
        cb.filter(labels);
    }
    var changed = false;
    const hits = cb.results();
    if (hits.len == 0) ui.muted(@src(), t, 1, "No results found.", false);
    for (hits, 0..) |h, k| {
        const i: usize = h.index;
        var r = ui.row(@src(), t, 10 + k, .{ .expand = .horizontal, .radius = t.radius.sm, .fill = if (cb.isPicked(i)) t.colors.accent else null, .pad = ui.Pad.xy(4, 0) });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, labels[i], t.colors.popover_foreground, true)) {
            if (cb.multiple) cb.multi ^= @as(u64, 1) << @intCast(i) else {
                cb.selected = i;
                cb.open = false;
            }
            changed = true;
        }
        if (cb.isPicked(i)) ui.dot(@src(), t, 1, t.colors.primary, 6, true);
    }
    return changed;
}

/// Date Picker: trigger shows the model's formatted label; the calendar opens attached below.
pub fn datePicker(src: Src, t: *const Tokens, id: usize, state: *picker_m.State, o: cal_m.Options) bool {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var lb: [64]u8 = undefined;
    var tb: [72]u8 = undefined;
    if (ui.button(@src(), t, 0, ui.fmt(&tb, "{s}   [cal]", .{picker_m.label(state.*, o, &lb, "Pick a date")}), .{ .fill = t.colors.background, .text = t.colors.foreground, .border = t.colors.input, .radius = t.radius.md, .min_w = 200, .in_row = false })) state.toggle();
    if (!state.open) return false;
    var changed = false;
    var picked: ?data.date.Date = null;
    const before = state.cal;
    if (data.calendar(@src(), t, 1, &state.cal, o)) {
        changed = true;
        picked = state.cal.focus;
    }
    if (picked) |d| {
        state.cal = before; // let the picker model apply the selection (it also closes the popup)
        state.pick(o, d);
    }
    return changed;
}

// ------------------------------------------------------------------ Questionnaire
/// Multi-step form: one question at a time, progress, Back/Next, required-answer errors.
pub fn questionnaire(src: Src, t: *const Tokens, id: usize, s: anytype, qs: []const quest_m.Question, text_edit: []u8) bool {
    var c = ui.col(src, t, id, .{ .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(12), .fill = t.colors.card, .min_w = 340 });
    defer c.deinit();
    {
        var tr = ui.row(@src(), t, 0, .{ .fill = t.colors.secondary, .radius = 3, .min_w = 320, .min_h = 4, .pad = .{} });
        defer tr.deinit();
        ui.rect(@src(), t, 0, .{ .fill = t.colors.primary, .radius = 3, .min_w = 320 * s.progress(qs), .min_h = 4 });
    }
    if (s.finished) {
        ui.text(@src(), t, 1, "Thanks! All answers recorded.", t.colors.foreground, .heading, false);
        if (actions.button(@src(), t, 2, "Back", .{ .variant = .outline, .size = .sm }, false)) s.back(qs);
        return false;
    }
    const q = qs[s.current];
    var nb: [32]u8 = undefined;
    ui.muted(@src(), t, 3, ui.fmt(&nb, "Question {d} of {d}", .{ s.current + 1, qs.len }), false);
    ui.text(@src(), t, 4, q.prompt, t.colors.foreground, .heading, false);
    const a = s.answers[s.current];
    switch (q.kind) {
        .single, .multiple => for (q.options, 0..) |opt, i| {
            const on = switch (a) {
                .choice => |ch| ch == i,
                .choices => |bits| (bits >> @intCast(i)) & 1 == 1,
                else => false,
            };
            if (ui.button(@src(), t, 10 + i, opt, .{ .fill = if (on) t.colors.accent else null, .text = t.colors.foreground, .border = if (on) t.colors.ring else t.colors.border, .radius = t.radius.md, .expand = .horizontal, .in_row = false })) {
                if (q.kind == .single) s.answer(.{ .choice = @intCast(i) }) else s.toggleChoice(@intCast(i));
            }
        },
        .yes_no => {
            var r = ui.row(@src(), t, 5, .{});
            defer r.deinit();
            const yes = a == .yes_no and a.yes_no;
            const no = a == .yes_no and !a.yes_no;
            if (actions.button(@src(), t, 0, "Yes", .{ .variant = if (yes) .default else .outline, .size = .sm }, true)) s.answer(.{ .yes_no = true });
            if (actions.button(@src(), t, 1, "No", .{ .variant = if (no) .default else .outline, .size = .sm }, true)) s.answer(.{ .yes_no = false });
        },
        .rating => {
            var r = ui.row(@src(), t, 6, .{});
            defer r.deinit();
            for (1..@as(usize, q.max_rating) + 1) |k| {
                var kb: [4]u8 = undefined;
                const on = a == .rating and a.rating >= k;
                if (ui.button(@src(), t, k, ui.fmt(&kb, "{d}", .{k}), .{ .fill = if (on) t.colors.primary else null, .text = if (on) t.colors.primary_foreground else t.colors.foreground, .border = t.colors.border, .radius = t.radius.md })) s.answer(.{ .rating = @intCast(k) });
            }
        },
        .text => if (ui.entry(@src(), t, 7, text_edit, .{ .placeholder = "Your answer", .width = 300 })) s.answer(.{ .text = ui.sliceZ(text_edit) }),
    }
    if (s.error_at != null) ui.text(@src(), t, 8, "Please answer this question.", t.colors.destructive, .body, false);
    var nav = ui.row(@src(), t, 9, .{ .expand = .horizontal, .margin = .{ .t = 8 } });
    defer nav.deinit();
    if (actions.button(@src(), t, 0, "Back", .{ .variant = .ghost, .size = .sm, .disabled = s.current == 0 }, true)) s.back(qs);
    ui.spacer(@src(), t, 1, .horizontal);
    var moved = false;
    if (actions.button(@src(), t, 2, if (s.current + 1 == qs.len) "Submit" else "Next", .{ .size = .sm }, true)) moved = s.next(qs);
    return moved;
}
