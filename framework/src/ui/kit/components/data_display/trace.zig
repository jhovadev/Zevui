//! Trace — span waterfall (OpenTelemetry-like): bounds, bar geometry, depth, collapse, slowest span.
const std = @import("std");

pub const Status = enum { ok, @"error", running };
pub const Span = struct { name: []const u8, start_us: u64, dur_us: u64, depth: u16, status: Status = .ok, service: []const u8 = "" };

pub const Bounds = struct { start: u64, end: u64 };
pub fn bounds(spans: []const Span) Bounds {
    if (spans.len == 0) return .{ .start = 0, .end = 1 };
    var b = Bounds{ .start = std.math.maxInt(u64), .end = 0 };
    for (spans) |s| {
        b.start = @min(b.start, s.start_us);
        b.end = @max(b.end, s.start_us + s.dur_us);
    }
    if (b.end == b.start) b.end += 1;
    return b;
}

pub const Bar = struct { x: f32, w: f32 };
/// Bar position as fraction [0,1] of the timeline; minimum visible width `min_frac`.
pub fn bar(s: Span, b: Bounds, min_frac: f32) Bar {
    const total: f32 = @floatFromInt(b.end - b.start);
    const x = @as(f32, @floatFromInt(s.start_us - b.start)) / total;
    return .{ .x = x, .w = @max(min_frac, @as(f32, @floatFromInt(s.dur_us)) / total) };
}

/// Visible span indices given collapsed parents (bit i set = span i collapsed).
pub fn visible(spans: []const Span, collapsed: []const bool, out: []u32) []u32 {
    var n: usize = 0;
    var skip_depth: ?u16 = null;
    for (spans, 0..) |s, i| {
        if (skip_depth) |d| {
            if (s.depth > d) continue;
            skip_depth = null;
        }
        if (n < out.len) {
            out[n] = @intCast(i);
            n += 1;
        }
        if (i < collapsed.len and collapsed[i]) skip_depth = s.depth;
    }
    return out[0..n];
}

pub fn slowest(spans: []const Span) ?usize {
    var best: ?usize = null;
    for (spans, 0..) |s, i| if (best == null or s.dur_us > spans[best.?].dur_us) {
        best = i;
    };
    return best;
}

pub fn errorCount(spans: []const Span) usize {
    var n: usize = 0;
    for (spans) |s| n += @intFromBool(s.status == .@"error");
    return n;
}

test "waterfall" {
    const spans = [_]Span{
        .{ .name = "GET /chat", .start_us = 1000, .dur_us = 1000, .depth = 0 },
        .{ .name = "db.query", .start_us = 1100, .dur_us = 300, .depth = 1 },
        .{ .name = "row decode", .start_us = 1150, .dur_us = 10, .depth = 2, .status = .@"error" },
        .{ .name = "llm.call", .start_us = 1500, .dur_us = 450, .depth = 1 },
    };
    const b = bounds(&spans);
    const br = bar(spans[3], b, 0.005);
    try std.testing.expectApproxEqAbs(@as(f32, 0.5), br.x, 1e-6);
    try std.testing.expectApproxEqAbs(@as(f32, 0.45), br.w, 1e-6);
    var buf: [8]u32 = undefined;
    try std.testing.expectEqualSlices(u32, &.{ 0, 1, 3 }, visible(&spans, &.{ false, true, false, false }, &buf));
    try std.testing.expectEqual(@as(?usize, 0), slowest(&spans));
    try std.testing.expectEqual(@as(usize, 1), errorCount(&spans));
}
