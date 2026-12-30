//! Backend-independent RGBA color. Converted to `dvui.Color` by the adapter layer.
const std = @import("std");

pub const Color = struct {
    r: u8,
    g: u8,
    b: u8,
    a: u8 = 255,

    pub fn hex(v: u32) Color {
        return .{ .r = @truncate(v >> 16), .g = @truncate(v >> 8), .b = @truncate(v), .a = 255 };
    }

    pub fn withAlpha(c: Color, a: u8) Color {
        return .{ .r = c.r, .g = c.g, .b = c.b, .a = a };
    }

    /// Linear interpolation in sRGB space; t is clamped to [0,1].
    pub fn mix(a: Color, b: Color, t: f32) Color {
        const k = std.math.clamp(t, 0, 1);
        return .{
            .r = lerp8(a.r, b.r, k),
            .g = lerp8(a.g, b.g, k),
            .b = lerp8(a.b, b.b, k),
            .a = lerp8(a.a, b.a, k),
        };
    }

    fn lerp8(x: u8, y: u8, t: f32) u8 {
        const v = @as(f32, @floatFromInt(x)) + (@as(f32, @floatFromInt(y)) - @as(f32, @floatFromInt(x))) * t;
        return @intFromFloat(@round(std.math.clamp(v, 0, 255)));
    }

    /// WCAG 2.x relative luminance.
    pub fn luminance(c: Color) f32 {
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
    }

    fn channel(v: u8) f32 {
        const s = @as(f32, @floatFromInt(v)) / 255.0;
        return if (s <= 0.04045) s / 12.92 else std.math.pow(f32, (s + 0.055) / 1.055, 2.4);
    }

    pub fn contrastRatio(a: Color, b: Color) f32 {
        const la = a.luminance();
        const lb = b.luminance();
        return (@max(la, lb) + 0.05) / (@min(la, lb) + 0.05);
    }

    pub fn eql(a: Color, b: Color) bool {
        return a.r == b.r and a.g == b.g and a.b == b.b and a.a == b.a;
    }
};

test "hex, mix and contrast" {
    const w = Color.hex(0xffffff);
    const k = Color.hex(0x000000);
    try std.testing.expectEqual(@as(u8, 128), w.mix(k, 0.5).r);
    try std.testing.expectApproxEqAbs(@as(f32, 21.0), w.contrastRatio(k), 0.01);
    try std.testing.expect(Color.hex(0x18181b).eql(.{ .r = 0x18, .g = 0x18, .b = 0x1b }));
}
