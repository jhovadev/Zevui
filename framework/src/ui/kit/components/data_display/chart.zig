//! Chart — data model + native geometry for bar, line, area and pie/donut charts.
//! Output is written into caller-provided buffers: zero allocation per redraw.
const std = @import("std");
const g = @import("../../core/geometry.zig");

pub const Kind = enum { bar, line, area, pie };

pub const Series = struct { name: []const u8, values: []const f32, color_index: u3 = 0 };

pub const Scale = struct {
    min: f32,
    max: f32,
    step: f32,
    pub fn ticks(s: Scale, out: []f32) []f32 {
        var n: usize = 0;
        var v = s.min;
        while (v <= s.max + s.step * 0.5 and n < out.len) : (v += s.step) {
            out[n] = v;
            n += 1;
        }
        return out[0..n];
    }
    pub fn map(s: Scale, v: f32, px0: f32, px1: f32) f32 {
        if (s.max == s.min) return px0;
        return px0 + (v - s.min) / (s.max - s.min) * (px1 - px0);
    }
};

/// "Nice numbers" axis (Heckbert). Always includes zero for bar/area charts.
pub fn niceScale(lo_in: f32, hi_in: f32, max_ticks: u32, include_zero: bool) Scale {
    var lo = lo_in;
    var hi = hi_in;
    if (include_zero) {
        lo = @min(lo, 0);
        hi = @max(hi, 0);
    }
    if (lo == hi) hi = lo + 1;
    const range = niceNum(hi - lo, false);
    const step = niceNum(range / @as(f32, @floatFromInt(@max(max_ticks, 2) - 1)), true);
    return .{ .min = @floor(lo / step) * step, .max = @ceil(hi / step) * step, .step = step };
}
fn niceNum(x: f32, round: bool) f32 {
    const e = @floor(std.math.log10(x));
    const f = x / std.math.pow(f32, 10, e);
    const nf: f32 = if (round)
        (if (f < 1.5) 1 else if (f < 3) 2 else if (f < 7) 5 else 10)
    else
        (if (f <= 1) 1 else if (f <= 2) 2 else if (f <= 5) 5 else 10);
    return nf * std.math.pow(f32, 10, e);
}

pub fn extent(series: []const Series, stacked: bool) [2]f32 {
    var lo: f32 = std.math.inf(f32);
    var hi: f32 = -std.math.inf(f32);
    if (series.len == 0) return .{ 0, 1 };
    const n = series[0].values.len;
    for (0..n) |i| {
        var acc: f32 = 0;
        for (series) |s| {
            const v = if (i < s.values.len) s.values[i] else 0;
            if (stacked) acc += v else {
                lo = @min(lo, v);
                hi = @max(hi, v);
            }
        }
        if (stacked) {
            lo = @min(lo, acc);
            hi = @max(hi, acc);
        }
    }
    if (lo > hi) return .{ 0, 1 };
    return .{ lo, hi };
}

/// Grouped (or stacked) bars for `series` within `plot`. Writes one rect per value.
pub fn bars(series: []const Series, plot: g.Rect, scale: Scale, stacked: bool, gap_ratio: f32, out: []g.Rect) []g.Rect {
    if (series.len == 0) return out[0..0];
    const n = series[0].values.len;
    if (n == 0) return out[0..0];
    const band = plot.w / @as(f32, @floatFromInt(n));
    const inner = band * (1 - gap_ratio);
    const per = if (stacked) inner else inner / @as(f32, @floatFromInt(series.len));
    const y0 = scale.map(0, plot.bottom(), plot.y);
    var k: usize = 0;
    for (0..n) |i| {
        var acc: f32 = 0;
        for (series, 0..) |s, si| {
            if (k >= out.len) return out[0..k];
            const v = if (i < s.values.len) s.values[i] else 0;
            const base = if (stacked) acc else 0;
            const top = scale.map(base + v, plot.bottom(), plot.y);
            const bot = if (stacked) scale.map(base, plot.bottom(), plot.y) else y0;
            const x = plot.x + band * @as(f32, @floatFromInt(i)) + (band - inner) / 2 + (if (stacked) 0 else per * @as(f32, @floatFromInt(si)));
            out[k] = .{ .x = x, .y = @min(top, bot), .w = per, .h = @abs(bot - top) };
            acc += v;
            k += 1;
        }
    }
    return out[0..k];
}

/// Polyline points for one series (line/area). Category-centered x positions.
pub fn points(values: []const f32, plot: g.Rect, scale: Scale, out: []g.Point) []g.Point {
    const n = @min(values.len, out.len);
    if (n == 0) return out[0..0];
    const step = if (values.len > 1) plot.w / @as(f32, @floatFromInt(values.len - 1)) else 0;
    for (values[0..n], 0..) |v, i| out[i] = .{ .x = plot.x + step * @as(f32, @floatFromInt(i)), .y = scale.map(v, plot.bottom(), plot.y) };
    return out[0..n];
}

pub const Slice = struct { start: f32, end: f32, fraction: f32 };
/// Pie/donut slices in radians, starting at 12 o'clock, clockwise. Negative values ignored.
pub fn slices(values: []const f32, out: []Slice) []Slice {
    var total: f32 = 0;
    for (values) |v| total += @max(v, 0);
    const n = @min(values.len, out.len);
    var a: f32 = -std.math.pi / 2.0;
    for (values[0..n], 0..) |v, i| {
        const f = if (total > 0) @max(v, 0) / total else 0;
        out[i] = .{ .start = a, .end = a + f * 2 * std.math.pi, .fraction = f };
        a = out[i].end;
    }
    return out[0..n];
}

/// Tooltip hit-test: nearest category index for pointer x.
pub fn nearestIndex(x: f32, plot: g.Rect, n: usize, kind: Kind) ?usize {
    if (n == 0 or x < plot.x or x > plot.right()) return null;
    const rel = (x - plot.x) / plot.w;
    const nf: f32 = @floatFromInt(n);
    const idx: usize = if (kind == .bar) @intFromFloat(@floor(rel * nf)) else @intFromFloat(@round(rel * (nf - 1)));
    return @min(idx, n - 1);
}

test "nice scale" {
    const s = niceScale(3, 97, 5, true);
    try std.testing.expectEqual(@as(f32, 0), s.min);
    try std.testing.expectEqual(@as(f32, 100), s.max);
    try std.testing.expectEqual(@as(f32, 20), s.step);
    var tb: [16]f32 = undefined;
    try std.testing.expectEqual(@as(usize, 6), s.ticks(&tb).len);
}

test "grouped and stacked bars, pie, hit test" {
    const a = [_]f32{ 10, 20 };
    const b = [_]f32{ 5, 5 };
    const ss = [_]Series{ .{ .name = "a", .values = &a }, .{ .name = "b", .values = &b } };
    const plot = g.Rect{ .w = 200, .h = 100 };
    var buf: [8]g.Rect = undefined;
    const sc = niceScale(0, extent(&ss, true)[1], 5, true);
    const st = bars(&ss, plot, sc, true, 0.2, &buf);
    try std.testing.expectEqual(@as(usize, 4), st.len);
    try std.testing.expectApproxEqAbs(st[0].y, st[1].y + st[1].h, 1e-3); // b sits on a
    var sl: [3]Slice = undefined;
    const p = slices(&.{ 1, 1, 2 }, &sl);
    try std.testing.expectApproxEqAbs(@as(f32, 0.5), p[2].fraction, 1e-6);
    try std.testing.expectApproxEqAbs(@as(f32, 1.5 * std.math.pi), p[2].end, 1e-5);
    try std.testing.expectEqual(@as(?usize, 1), nearestIndex(150, plot, 2, .bar));
}
