//! Avatar — image with fallback initials, deterministic color, status dot and group stacking.
const std = @import("std");
const fmt = @import("../../primitives/format.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;
const Color = @import("../../core/color.zig").Color;

pub const ImageStatus = enum { idle, loading, loaded, failed };
pub const Presence = enum { none, online, away, busy, offline };
pub const Size = enum { sm, default, lg };

pub const Options = struct { name: []const u8, size: Size = .default, image: ImageStatus = .idle, presence: Presence = .none };

pub fn diameter(s: Size) f32 {
    return switch (s) {
        .sm => 24,
        .default => 32,
        .lg => 40,
    };
}
/// Fallback is shown until the image is loaded (and forever if it failed).
pub fn showFallback(o: Options) bool {
    return o.image != .loaded;
}
pub fn initials(o: Options, buf: *[8]u8) []const u8 {
    return fmt.initials(o.name, buf);
}
/// Stable color per name (FNV-1a over bytes → chart palette).
pub fn fallbackColor(t: *const Tokens, name: []const u8) Color {
    var h: u32 = 2166136261;
    for (name) |c| h = (h ^ c) *% 16777619;
    return t.colors.chart[h % 5];
}
pub fn presenceColor(t: *const Tokens, p: Presence) ?Color {
    return switch (p) {
        .none => null,
        .online => t.colors.success,
        .away => t.colors.warning,
        .busy => t.colors.destructive,
        .offline => t.colors.muted_foreground,
    };
}
/// Avatar group: x offset of item i with overlap; returns number shown and overflow "+N".
pub const GroupLayout = struct { shown: usize, overflow: usize };
pub fn group(count: usize, max_shown: usize) GroupLayout {
    if (count <= max_shown) return .{ .shown = count, .overflow = 0 };
    return .{ .shown = max_shown -| 1, .overflow = count - (max_shown -| 1) };
}
pub fn groupX(i: usize, s: Size) f32 {
    return @as(f32, @floatFromInt(i)) * diameter(s) * 0.75;
}

test "avatar fallback, color stability, group overflow" {
    const t = Tokens.resolve(.{});
    var b: [8]u8 = undefined;
    try std.testing.expectEqualStrings("JV", initials(.{ .name = "Jhoan Vergara" }, &b));
    try std.testing.expect(fallbackColor(&t, "Jhoan").eql(fallbackColor(&t, "Jhoan")));
    try std.testing.expect(showFallback(.{ .name = "x", .image = .failed }));
    const g = group(7, 4);
    try std.testing.expectEqual(@as(usize, 3), g.shown);
    try std.testing.expectEqual(@as(usize, 4), g.overflow);
}
