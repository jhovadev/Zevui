//! Empty — empty-state block: media, title, description, primary/secondary actions; centered layout.
const std = @import("std");
const g = @import("../../core/geometry.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Media = enum { none, icon, avatar, illustration };
pub const Options = struct { media: Media = .icon, title: []const u8, description: []const u8 = "", actions: u2 = 0, bordered: bool = false };

pub const Layout = struct { media: ?g.Rect, title_y: f32, desc_y: f32, actions_y: f32, content_w: f32, height: f32 };

/// Vertical stack centered in `area`; content width capped for readable line length.
pub fn layout(t: *const Tokens, area: g.Rect, o: Options, desc_lines: u32) Layout {
    const gap = t.metrics.gap * 1.5;
    const media_h: f32 = switch (o.media) {
        .none => 0,
        .icon => 40,
        .avatar => 48,
        .illustration => 120,
    };
    const title_h = t.type.h4.line_height;
    const desc_h = t.type.muted.line_height * @as(f32, @floatFromInt(if (o.description.len == 0) 0 else desc_lines));
    const act_h = if (o.actions > 0) t.metrics.control_h else 0;
    var h = title_h;
    if (media_h > 0) h += media_h + gap;
    if (desc_h > 0) h += desc_h + gap * 0.5;
    if (act_h > 0) h += act_h + gap * 1.5;
    const y0 = area.y + @max(0, (area.h - h) / 2);
    const cw = @min(area.w - 2 * t.spacing.at(4), 384);
    var y = y0;
    const media: ?g.Rect = if (media_h > 0) .{ .x = area.x + (area.w - media_h) / 2, .y = y, .w = media_h, .h = media_h } else null;
    if (media_h > 0) y += media_h + gap;
    const ty = y;
    y += title_h + gap * 0.5;
    const dy = y;
    y += desc_h + gap * 1.5;
    return .{ .media = media, .title_y = ty, .desc_y = dy, .actions_y = y, .content_w = cw, .height = h };
}

test "empty layout centered" {
    const t = Tokens.resolve(.{});
    const l = layout(&t, .{ .w = 600, .h = 400 }, .{ .title = "No results", .description = "Try another query", .actions = 1 }, 1);
    try std.testing.expect(l.media.?.y > 0 and l.actions_y < 400);
    try std.testing.expectEqual(@as(f32, 384), l.content_w);
}
