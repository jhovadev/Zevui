//! Marker — text highlighting: merges overlapping marked ranges and finds query occurrences,
//! producing render segments (plain / marked / active match). Allocation-free.
const std = @import("std");
const style = @import("../../core/style.zig");

pub const Range = struct { start: u32, end: u32, tone: style.Tone = .warning };
pub const Segment = struct { start: u32, end: u32, marked: bool, active: bool = false, tone: style.Tone = .warning };

/// Sorts and merges ranges in place; returns merged prefix.
pub fn normalize(ranges: []Range) []Range {
    if (ranges.len == 0) return ranges;
    std.sort.insertion(Range, ranges, {}, struct {
        fn lt(_: void, a: Range, b: Range) bool {
            return a.start < b.start;
        }
    }.lt);
    var w: usize = 0;
    for (ranges[1..]) |r| {
        if (r.start <= ranges[w].end) {
            ranges[w].end = @max(ranges[w].end, r.end);
        } else {
            w += 1;
            ranges[w] = r;
        }
    }
    return ranges[0 .. w + 1];
}

/// Case-insensitive, non-overlapping occurrences of `q` in `text`.
pub fn find(text: []const u8, q: []const u8, out: []Range) []Range {
    if (q.len == 0) return out[0..0];
    var n: usize = 0;
    var i: usize = 0;
    while (i + q.len <= text.len and n < out.len) {
        if (std.ascii.eqlIgnoreCase(text[i .. i + q.len], q)) {
            out[n] = .{ .start = @intCast(i), .end = @intCast(i + q.len) };
            n += 1;
            i += q.len;
        } else i += 1;
    }
    return out[0..n];
}

/// Splits `len` bytes into plain/marked segments from normalized `ranges`.
pub fn segments(len: usize, ranges: []const Range, active: ?usize, out: []Segment) []Segment {
    var n: usize = 0;
    var pos: u32 = 0;
    for (ranges, 0..) |r, i| {
        if (n + 2 > out.len) break;
        if (r.start > pos) {
            out[n] = .{ .start = pos, .end = r.start, .marked = false };
            n += 1;
        }
        out[n] = .{ .start = r.start, .end = @min(r.end, @as(u32, @intCast(len))), .marked = true, .active = active == i, .tone = r.tone };
        n += 1;
        pos = r.end;
    }
    if (pos < len and n < out.len) {
        out[n] = .{ .start = pos, .end = @intCast(len), .marked = false };
        n += 1;
    }
    return out[0..n];
}

test "find, merge, segment" {
    const txt = "Zig zag ZIG";
    var rb: [8]Range = undefined;
    const hits = find(txt, "zig", &rb);
    try std.testing.expectEqual(@as(usize, 2), hits.len);
    var mr = [_]Range{ .{ .start = 5, .end = 9 }, .{ .start = 0, .end = 3 }, .{ .start = 2, .end = 6 } };
    const m = normalize(&mr);
    try std.testing.expectEqual(@as(usize, 1), m.len);
    try std.testing.expectEqual(@as(u32, 9), m[0].end);
    var sb: [8]Segment = undefined;
    const segs = segments(txt.len, hits, 1, &sb);
    try std.testing.expectEqual(@as(usize, 3), segs.len);
    try std.testing.expect(segs[2].active and segs[2].marked);
}
