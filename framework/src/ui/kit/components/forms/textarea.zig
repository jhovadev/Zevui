//! Textarea — multiline editing with line/column, vertical navigation, auto-resize rows
//! and character counter.
const std = @import("std");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;

pub const Options = struct { min_rows: u16 = 3, max_rows: u16 = 12, max_chars: ?usize = null, disabled: bool = false };

pub fn State(comptime cap: usize) type {
    return struct {
        const Self = @This();
        buf: TextBuffer(cap) = .{},

        pub fn text(s: *const Self) []const u8 {
            return s.buf.text();
        }
        pub fn newline(s: *Self) void {
            _ = s.buf.insert("\n");
        }
        pub fn lines(s: *const Self) usize {
            return std.mem.count(u8, s.text(), "\n") + 1;
        }
        pub const Pos = struct { line: usize, col: usize };
        pub fn cursorPos(s: *const Self) Pos {
            const t = s.text()[0..s.buf.cursor];
            const ls = if (std.mem.lastIndexOfScalar(u8, t, '\n')) |i| i + 1 else 0;
            return .{ .line = std.mem.count(u8, t, "\n"), .col = std.unicode.utf8CountCodepoints(t[ls..]) catch t.len - ls };
        }
        fn lineStart(t: []const u8, i: usize) usize {
            return if (std.mem.lastIndexOfScalar(u8, t[0..i], '\n')) |k| k + 1 else 0;
        }
        /// Up/Down keep the column (clamped to line length).
        pub fn vertical(s: *Self, down: bool) void {
            const t = s.text();
            const c = s.buf.cursor;
            const ls = lineStart(t, c);
            const col = c - ls;
            if (down) {
                const nl = std.mem.indexOfScalarPos(u8, t, c, '\n') orelse return;
                const next_end = std.mem.indexOfScalarPos(u8, t, nl + 1, '\n') orelse t.len;
                s.buf.cursor = @min(nl + 1 + col, next_end);
            } else {
                if (ls == 0) return;
                const pls = lineStart(t, ls - 1);
                s.buf.cursor = @min(pls + col, ls - 1);
            }
            while (s.buf.cursor < t.len and (t[s.buf.cursor] & 0xC0) == 0x80) s.buf.cursor -= 1;
            s.buf.anchor = null;
        }
        /// Rows to display given wrapped line count.
        pub fn rows(o: Options, visual_lines: usize) u16 {
            return @intCast(std.math.clamp(visual_lines, o.min_rows, o.max_rows));
        }
        pub fn counter(s: *const Self, o: Options, buf: []u8) ?[]const u8 {
            const mx = o.max_chars orelse return null;
            return std.fmt.bufPrint(buf, "{d}/{d}", .{ s.buf.codepoints(), mx }) catch null;
        }
    };
}

test "textarea navigation" {
    var s = State(256){};
    s.buf.max_codepoints = 100;
    _ = s.buf.insert("first line\nab\nthird");
    try std.testing.expectEqual(@as(usize, 3), s.lines());
    s.vertical(false); // from col 5 of "third" → "ab" clamps to col 2
    try std.testing.expectEqual(@as(usize, 1), s.cursorPos().line);
    try std.testing.expectEqual(@as(usize, 2), s.cursorPos().col);
    s.vertical(false);
    try std.testing.expectEqual(@as(usize, 0), s.cursorPos().line);
    s.vertical(true);
    s.vertical(true);
    try std.testing.expectEqual(@as(usize, 2), s.cursorPos().line);
    try std.testing.expectEqual(@as(u16, 3), State(256).rows(.{}, 1));
    var b: [16]u8 = undefined;
    try std.testing.expectEqualStrings("19/100", s.counter(.{ .max_chars = 100 }, &b).?);
}
