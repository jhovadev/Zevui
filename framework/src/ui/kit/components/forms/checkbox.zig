//! Checkbox — tri-state (unchecked/checked/indeterminate) with parent/children aggregation.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Value = enum { unchecked, checked, indeterminate };

pub fn toggle(v: Value) Value {
    return if (v == .checked) .unchecked else .checked; // indeterminate → checked (WAI-ARIA)
}
/// Parent value derived from children.
pub fn aggregate(children: []const bool) Value {
    var on: usize = 0;
    for (children) |c| on += @intFromBool(c);
    return if (on == 0) .unchecked else if (on == children.len) .checked else .indeterminate;
}
/// Clicking a parent sets all children.
pub fn setAll(children: []bool, v: Value) void {
    for (children) |*c| c.* = v == .checked;
}
pub fn paint(t: *const Tokens, v: Value, i: style.Interaction) style.Paint {
    const on = v != .unchecked;
    return .{
        .fill = if (on) t.colors.primary else .{ .r = 0, .g = 0, .b = 0, .a = 0 },
        .text = t.colors.primary_foreground,
        .border = if (i.invalid) t.colors.destructive else if (on) t.colors.primary else t.colors.input,
        .ring = if (i.focused) t.colors.ring else null,
        .opacity = if (i.disabled) 128 else 255,
    };
}

test "tri-state aggregation" {
    var kids = [_]bool{ true, false, true };
    try std.testing.expectEqual(Value.indeterminate, aggregate(&kids));
    setAll(&kids, toggle(aggregate(&kids)));
    try std.testing.expectEqual(Value.checked, aggregate(&kids));
}
