//! F10 Badge/Kbd entry points (signatures preserved) delegating to `data.zig` / `actions.zig`.
const std = @import("std");
const model = @import("../components/data_display/badge.zig");
const kbd = @import("../components/actions/kbd.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const data = @import("data.zig");
const actions = @import("actions.zig");

pub const Variant = model.Variant;
pub fn draw(src: std.builtin.SourceLocation, label: []const u8, v: Variant, t: *const Tokens, id_extra: usize) void {
    data.badge(src, t, id_extra, label, v);
}
pub fn count(src: std.builtin.SourceLocation, n: u32, max: u32, t: *const Tokens, id_extra: usize) void {
    data.badgeCount(src, t, id_extra, n, max);
}
pub fn shortcut(src: std.builtin.SourceLocation, spec: []const u8, platform: kbd.Platform, t: *const Tokens, id_extra: usize) void {
    actions.kbd(src, t, id_extra, spec, platform);
}
