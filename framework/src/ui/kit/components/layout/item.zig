//! Item — flexible list row: media | title+description | actions. Variants: default, outline, muted.
const std = @import("std");
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;
const g = @import("../../core/geometry.zig");

pub const Variant = enum { default, outline, muted };
pub const Size = enum { default, sm };
pub const Options = struct { variant: Variant = .default, size: Size = .default, media_w: f32 = 0, actions_w: f32 = 0, href: bool = false };

pub const Slots = struct { media: g.Rect, content: g.Rect, actions: g.Rect, paint: style.Paint, radius: f32 };

pub fn layout(t: *const Tokens, r: g.Rect, o: Options, i: style.Interaction) Slots {
    const pad = if (o.size == .sm) t.metrics.pad_y + 2 else t.metrics.pad_x;
    const gap = t.metrics.gap * 1.5;
    var p: style.Paint = switch (o.variant) {
        .default => .{ .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .text = t.colors.foreground },
        .outline => .{ .fill = .{ .r = 0, .g = 0, .b = 0, .a = 0 }, .text = t.colors.foreground, .border = t.colors.border },
        .muted => .{ .fill = t.colors.muted.withAlpha(128), .text = t.colors.foreground },
    };
    if (o.href and i.hovered) p.fill = t.colors.accent.withAlpha(128);
    if (i.focused) p.ring = t.colors.ring;
    const inner = r.inset(pad);
    const media = g.Rect{ .x = inner.x, .y = inner.y, .w = o.media_w, .h = inner.h };
    const ax = inner.right() - o.actions_w;
    const cx = media.right() + (if (o.media_w > 0) gap else 0);
    return .{
        .media = media,
        .actions = .{ .x = ax, .y = inner.y, .w = o.actions_w, .h = inner.h },
        .content = .{ .x = cx, .y = inner.y, .w = @max(0, ax - cx - (if (o.actions_w > 0) gap else 0)), .h = inner.h },
        .paint = p,
        .radius = t.radius.md,
    };
}

test "slots never overlap" {
    const t = Tokens.resolve(.{});
    const s = layout(&t, .{ .w = 300, .h = 48 }, .{ .media_w = 32, .actions_w = 60 }, .{});
    try std.testing.expect(s.media.right() <= s.content.x and s.content.right() <= s.actions.x);
}
