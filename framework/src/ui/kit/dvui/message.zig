//! F10 Message entry point (signature preserved) delegating to `data.message`.
const std = @import("std");
const msg = @import("../components/data_display/message.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const data = @import("data.zig");

pub fn draw(src: std.builtin.SourceLocation, role: msg.Role, author: []const u8, text: []const u8, t: *const Tokens, id_extra: usize) void {
    const parts = [_]msg.Part{.{ .text = text }};
    _ = data.message(src, t, id_extra, .{ .id = id_extra, .role = role, .parts = &parts, .author = author }, .{ .show_actions = false });
}
