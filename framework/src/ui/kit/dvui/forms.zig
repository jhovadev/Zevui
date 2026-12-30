//! F10 form entry points (signatures preserved) delegating to `inputs.zig` / `actions.zig`.
const std = @import("std");
const field = @import("../components/forms/field.zig");
const switch_model = @import("../components/forms/switch.zig");
const radio = @import("../components/forms/radio_group.zig");
const toggle_group = @import("../components/actions/toggle_group.zig");
const checkbox_m = @import("../components/forms/checkbox.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const inputs = @import("inputs.zig");
const actions = @import("actions.zig");

pub const FieldOptions = struct {
    label: []const u8,
    description: []const u8 = "",
    placeholder: []const u8 = "",
    password: bool = false,
    rules: []const field.Rule = &.{},
    width: f32 = 240,
};
pub fn textField(src: std.builtin.SourceLocation, buffer: []u8, state: *field.State, o: FieldOptions, t: *const Tokens) bool {
    return inputs.field(src, t, 0, buffer, state, .{ .label = o.label, .description = o.description, .placeholder = o.placeholder, .password = o.password, .rules = o.rules, .width = o.width });
}
pub fn checkbox(src: std.builtin.SourceLocation, checked: *bool, label: []const u8, description: []const u8, t: *const Tokens) bool {
    var v: checkbox_m.Value = if (checked.*) .checked else .unchecked;
    const changed = inputs.checkbox(src, t, 0, &v, label, description, false);
    checked.* = v == .checked;
    return changed;
}
pub fn switchControl(src: std.builtin.SourceLocation, state: *switch_model.State, label: []const u8, disabled: bool, t: *const Tokens) bool {
    return inputs.switchControl(src, t, 0, state, label, disabled);
}
pub fn radioGroup(src: std.builtin.SourceLocation, state: *radio.State, options: []const []const u8, disabled: ?[]const bool, t: *const Tokens) bool {
    return inputs.radioGroup(src, t, 0, state, options, disabled);
}
pub fn toggleGroup(src: std.builtin.SourceLocation, state: *toggle_group.State, mode: toggle_group.Mode, labels: []const []const u8, t: *const Tokens) bool {
    return actions.toggleGroup(src, t, 0, state, mode, labels, null);
}
