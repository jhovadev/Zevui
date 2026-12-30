//! F10 layout entry points (signatures preserved) delegating to `navigation.zig` / `data.zig`.
const std = @import("std");
const tabs = @import("../components/navigation/tabs.zig");
const pagination = @import("../components/navigation/pagination.zig");
const typography = @import("../components/data_display/typography.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const ui = @import("ui.zig");
const nav = @import("navigation.zig");
const data = @import("data.zig");
const feedback = @import("feedback.zig");

pub const Box = ui.Box;
pub fn cardBegin(src: std.builtin.SourceLocation, title: []const u8, description: []const u8, t: *const Tokens) Box {
    return nav.card(src, t, 0, title, description, .{});
}
pub fn separator(src: std.builtin.SourceLocation, length: f32, t: *const Tokens) void {
    nav.separator(src, t, 0, .{}, length);
}
pub fn text(src: std.builtin.SourceLocation, v: typography.Variant, s: []const u8, t: *const Tokens, id_extra: usize) void {
    data.typography(src, t, id_extra, v, s);
}
pub fn tabList(src: std.builtin.SourceLocation, state: *tabs.State, labels: []const []const u8, t: *const Tokens) bool {
    return nav.tabs(src, t, 0, state, labels, .default, null);
}
pub fn disclosureHeader(src: std.builtin.SourceLocation, model: anytype, i: usize, title: []const u8, t: *const Tokens) bool {
    return nav.accordionItem(src, t, i, model, i, title);
}
pub fn breadcrumbs(src: std.builtin.SourceLocation, crumbs: []const []const u8, max_visible: usize, t: *const Tokens) ?usize {
    return nav.breadcrumb(src, t, 0, crumbs, max_visible);
}
pub fn pager(src: std.builtin.SourceLocation, state: *pagination.State, t: *const Tokens) bool {
    return nav.pagination(src, t, 0, state);
}
pub fn empty(src: std.builtin.SourceLocation, title: []const u8, description: []const u8, action: ?[]const u8, t: *const Tokens) bool {
    return feedback.empty(src, t, 0, .{ .title = title, .description = description }, action);
}
