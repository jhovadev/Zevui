//! Pure geometry used by component models (placement, aspect ratio, hit testing).
const std = @import("std");

pub const Point = struct { x: f32 = 0, y: f32 = 0 };
pub const Size = struct { w: f32 = 0, h: f32 = 0 };

pub const Rect = struct {
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 0,
    h: f32 = 0,

    pub fn contains(r: Rect, p: Point) bool {
        return p.x >= r.x and p.y >= r.y and p.x < r.x + r.w and p.y < r.y + r.h;
    }
    pub fn right(r: Rect) f32 {
        return r.x + r.w;
    }
    pub fn bottom(r: Rect) f32 {
        return r.y + r.h;
    }
    pub fn inset(r: Rect, d: f32) Rect {
        const dd = @min(d, @min(r.w, r.h) / 2);
        return .{ .x = r.x + dd, .y = r.y + dd, .w = r.w - 2 * dd, .h = r.h - 2 * dd };
    }
    /// Moves `r` so it lies within `bounds` when possible (keeps size).
    pub fn clampInto(r: Rect, bounds: Rect) Rect {
        var o = r;
        if (o.right() > bounds.right()) o.x = bounds.right() - o.w;
        if (o.bottom() > bounds.bottom()) o.y = bounds.bottom() - o.h;
        if (o.x < bounds.x) o.x = bounds.x;
        if (o.y < bounds.y) o.y = bounds.y;
        return o;
    }
};

pub const Insets = struct {
    top: f32 = 0,
    right: f32 = 0,
    bottom: f32 = 0,
    left: f32 = 0,
    pub fn all(v: f32) Insets {
        return .{ .top = v, .right = v, .bottom = v, .left = v };
    }
    pub fn xy(x: f32, y: f32) Insets {
        return .{ .top = y, .right = x, .bottom = y, .left = x };
    }
};

pub const Side = enum { top, right, bottom, left };
pub const Align = enum { start, center, end };
pub const Orientation = enum { horizontal, vertical };

test "clampInto" {
    const b = Rect{ .w = 100, .h = 100 };
    const r = (Rect{ .x = 90, .y = -5, .w = 20, .h = 20 }).clampInto(b);
    try std.testing.expectEqual(@as(f32, 80), r.x);
    try std.testing.expectEqual(@as(f32, 0), r.y);
}
