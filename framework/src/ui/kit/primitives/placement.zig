//! Floating-surface placement with flip + shift (Popover, Tooltip, Hover Card, menus, Select).
const std = @import("std");
const g = @import("../core/geometry.zig");

pub const Options = struct {
    side: g.Side = .bottom,
    @"align": g.Align = .start,
    offset: f32 = 4,
    /// Minimum distance to viewport edges.
    padding: f32 = 8,
    flip: bool = true,
};

pub const Result = struct { rect: g.Rect, side: g.Side };

fn place(anchor: g.Rect, size: g.Size, side: g.Side, al: g.Align, off: f32) g.Rect {
    var r = g.Rect{ .w = size.w, .h = size.h };
    switch (side) {
        .bottom => r.y = anchor.bottom() + off,
        .top => r.y = anchor.y - off - size.h,
        .right => r.x = anchor.right() + off,
        .left => r.x = anchor.x - off - size.w,
    }
    const horizontal = side == .top or side == .bottom;
    if (horizontal) {
        r.x = switch (al) {
            .start => anchor.x,
            .center => anchor.x + (anchor.w - size.w) / 2,
            .end => anchor.right() - size.w,
        };
    } else {
        r.y = switch (al) {
            .start => anchor.y,
            .center => anchor.y + (anchor.h - size.h) / 2,
            .end => anchor.bottom() - size.h,
        };
    }
    return r;
}

fn opposite(s: g.Side) g.Side {
    return switch (s) {
        .top => .bottom,
        .bottom => .top,
        .left => .right,
        .right => .left,
    };
}

fn fits(r: g.Rect, vp: g.Rect, pad: f32, side: g.Side) bool {
    return switch (side) {
        .bottom => r.bottom() <= vp.bottom() - pad,
        .top => r.y >= vp.y + pad,
        .right => r.right() <= vp.right() - pad,
        .left => r.x >= vp.x + pad,
    };
}

pub fn compute(anchor: g.Rect, size: g.Size, viewport: g.Rect, o: Options) Result {
    var side = o.side;
    var r = place(anchor, size, side, o.@"align", o.offset);
    if (o.flip and !fits(r, viewport, o.padding, side)) {
        const alt = place(anchor, size, opposite(side), o.@"align", o.offset);
        if (fits(alt, viewport, o.padding, opposite(side))) {
            side = opposite(side);
            r = alt;
        }
    }
    const inner = g.Rect{ .x = viewport.x + o.padding, .y = viewport.y + o.padding, .w = viewport.w - 2 * o.padding, .h = viewport.h - 2 * o.padding };
    return .{ .rect = r.clampInto(inner), .side = side };
}

test "flip near bottom edge and shift inside viewport" {
    const vp = g.Rect{ .w = 800, .h = 600 };
    const r = compute(.{ .x = 780, .y = 570, .w = 20, .h = 20 }, .{ .w = 200, .h = 100 }, vp, .{});
    try std.testing.expectEqual(g.Side.top, r.side);
    try std.testing.expectEqual(@as(f32, 592), r.rect.x);
    try std.testing.expectEqual(@as(f32, 570 - 4 - 100), r.rect.y);
}
