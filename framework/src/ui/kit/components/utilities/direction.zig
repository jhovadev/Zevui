//! Direction — LTR/RTL context: mirrors horizontal geometry, sides, alignment and arrow keys.
//! Pass `Dir` down explicitly (no global/context runtime).
const std = @import("std");
const g = @import("../../core/geometry.zig");

pub const Dir = enum { ltr, rtl };

pub fn mirrorX(d: Dir, r: g.Rect, container: g.Rect) g.Rect {
    if (d == .ltr) return r;
    return .{ .x = container.x + (container.right() - r.right()), .y = r.y, .w = r.w, .h = r.h };
}
pub fn side(d: Dir, s: g.Side) g.Side {
    if (d == .ltr) return s;
    return switch (s) {
        .left => .right,
        .right => .left,
        else => s,
    };
}
pub fn alignment(d: Dir, a: g.Align) g.Align {
    if (d == .ltr) return a;
    return switch (a) {
        .start => .end,
        .end => .start,
        .center => .center,
    };
}
/// Logical arrow: in RTL, ArrowLeft means "next".
pub fn logicalNext(d: Dir, arrow_right: bool) bool {
    return if (d == .ltr) arrow_right else !arrow_right;
}
/// Very small heuristic for auto direction: first strong char Hebrew/Arabic → RTL.
pub fn detect(text: []const u8) Dir {
    var it = (std.unicode.Utf8View.init(text) catch return .ltr).iterator();
    while (it.nextCodepoint()) |cp| {
        if ((cp >= 0x0590 and cp <= 0x08FF) or (cp >= 0xFB1D and cp <= 0xFDFF) or (cp >= 0xFE70 and cp <= 0xFEFF)) return .rtl;
        if ((cp >= 'A' and cp <= 'Z') or (cp >= 'a' and cp <= 'z') or (cp >= 0x00C0 and cp <= 0x024F)) return .ltr;
    }
    return .ltr;
}

test "rtl mirroring" {
    const c = g.Rect{ .w = 100, .h = 10 };
    try std.testing.expectEqual(@as(f32, 70), mirrorX(.rtl, .{ .x = 10, .w = 20, .h = 10 }, c).x);
    try std.testing.expectEqual(g.Side.left, side(.rtl, .right));
    try std.testing.expect(logicalNext(.rtl, false));
    try std.testing.expectEqual(Dir.rtl, detect("  مرحبا"));
    try std.testing.expectEqual(Dir.ltr, detect("Hola"));
}
