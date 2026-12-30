//! F10 Button entry points (signatures preserved) delegating to `actions.zig`.
const std = @import("std");
const model = @import("../components/actions/button.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const actions = @import("actions.zig");

pub const Options = model.Options;
/// Pass @src() from the call site; use `id_extra` when drawing buttons in a loop.
pub fn draw(src: std.builtin.SourceLocation, label: []const u8, o: Options, t: *const Tokens, id_extra: usize) bool {
    return actions.button(src, t, id_extra, label, o, false);
}
/// Button Group: returns the index clicked this frame.
pub fn group(src: std.builtin.SourceLocation, labels: []const []const u8, o: Options, t: *const Tokens) ?usize {
    return actions.buttonGroup(src, t, 0, labels, null, o);
}
