//! Typography — semantic text variants and a greedy word-wrapper parameterized by a measure fn
//! (the DVUI adapter passes real font metrics; tests use a monospace measure).
const std = @import("std");
const tokens = @import("../../core/tokens.zig");
const Tokens = tokens.Tokens;
const Color = @import("../../core/color.zig").Color;

pub const Variant = enum { h1, h2, h3, h4, lead, p, large, small, muted, code, blockquote, list_item };

pub const Resolved = struct { style: tokens.TextStyle, color: Color, space_before: f32, indent: f32 = 0 };

pub fn resolve(t: *const Tokens, v: Variant) Resolved {
    const ty = &t.type;
    const c = &t.colors;
    return switch (v) {
        .h1 => .{ .style = ty.h1, .color = c.foreground, .space_before = 0 },
        .h2 => .{ .style = ty.h2, .color = c.foreground, .space_before = 24 },
        .h3 => .{ .style = ty.h3, .color = c.foreground, .space_before = 16 },
        .h4 => .{ .style = ty.h4, .color = c.foreground, .space_before = 12 },
        .lead => .{ .style = ty.lead, .color = c.muted_foreground, .space_before = 0 },
        .p => .{ .style = ty.body, .color = c.foreground, .space_before = 12 },
        .large => .{ .style = .{ .size = ty.h4.size, .line_height = ty.h4.line_height, .weight = .semibold }, .color = c.foreground, .space_before = 0 },
        .small => .{ .style = ty.small, .color = c.foreground, .space_before = 0 },
        .muted => .{ .style = ty.muted, .color = c.muted_foreground, .space_before = 0 },
        .code => .{ .style = ty.code, .color = c.foreground, .space_before = 0 },
        .blockquote => .{ .style = ty.body, .color = c.muted_foreground, .space_before = 12, .indent = 16 },
        .list_item => .{ .style = ty.body, .color = c.foreground, .space_before = 4, .indent = 20 },
    };
}

pub const Measure = *const fn (ctx: ?*const anyopaque, text: []const u8, size: f32) f32;
pub const Line = struct { start: u32, end: u32 };

/// Greedy wrap honoring explicit newlines; long words are hard-broken at codepoint boundaries.
pub fn wrap(text: []const u8, max_w: f32, size: f32, measure: Measure, ctx: ?*const anyopaque, out: []Line) []Line {
    var n: usize = 0;
    var para_start: usize = 0;
    while (para_start <= text.len and n < out.len) {
        const nl = std.mem.indexOfScalarPos(u8, text, para_start, '\n') orelse text.len;
        var ls = para_start;
        var last_space: ?usize = null;
        var i = para_start;
        while (i < nl) {
            const nxt = nextCp(text, i);
            if (text[i] == ' ') last_space = i;
            if (measure(ctx, text[ls..nxt], size) > max_w + 0.01 and nxt - ls > 1) { // epsilon absorbs f32 rounding
                const brk = if (last_space) |sp| (if (sp > ls) sp else i) else i;
                if (n >= out.len) return out[0..n];
                out[n] = .{ .start = @intCast(ls), .end = @intCast(brk) };
                n += 1;
                ls = if (brk < nl and text[brk] == ' ') brk + 1 else brk;
                last_space = null;
                i = ls;
                continue;
            }
            i = nxt;
        }
        if (n >= out.len) break;
        out[n] = .{ .start = @intCast(ls), .end = @intCast(nl) };
        n += 1;
        if (nl == text.len) break;
        para_start = nl + 1;
    }
    return out[0..n];
}
fn nextCp(t: []const u8, i: usize) usize {
    var j = i + 1;
    while (j < t.len and (t[j] & 0xC0) == 0x80) j += 1;
    return j;
}

pub fn monoMeasure(_: ?*const anyopaque, text: []const u8, size: f32) f32 {
    const cps = std.unicode.utf8CountCodepoints(text) catch text.len;
    return @as(f32, @floatFromInt(cps)) * size * 0.6;
}

test "wrap words, newlines, long words" {
    var lines: [16]Line = undefined;
    const txt = "hello brave new world\nsupercalifragilistic";
    const ls = wrap(txt, 6 * 10, 10, monoMeasure, null, &lines); // 10 chars per line
    try std.testing.expectEqualStrings("hello", txt[ls[0].start..ls[0].end]);
    try std.testing.expectEqualStrings("brave new", txt[ls[1].start..ls[1].end]);
    try std.testing.expectEqualStrings("world", txt[ls[2].start..ls[2].end]);
    try std.testing.expectEqualStrings("supercalif", txt[ls[3].start..ls[3].end]);
    const t = Tokens.resolve(.{});
    try std.testing.expect(resolve(&t, .h1).style.size > resolve(&t, .p).style.size);
}
