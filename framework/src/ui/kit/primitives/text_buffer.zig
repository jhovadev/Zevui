//! Fixed-capacity UTF-8 edit buffer with cursor/selection. No heap; capacity is comptime.
//! Used by Input, Textarea, Combobox, Command, Prompt Input, Date Picker text entry.
const std = @import("std");

pub fn TextBuffer(comptime capacity: usize) type {
    return struct {
        const Self = @This();
        bytes: [capacity]u8 = undefined,
        len: usize = 0,
        cursor: usize = 0,
        /// Selection anchor; selection is [min(anchor,cursor), max(anchor,cursor)).
        anchor: ?usize = null,
        max_codepoints: ?usize = null,

        pub fn init(initial: []const u8) Self {
            var b = Self{};
            b.setText(initial);
            return b;
        }
        pub fn text(b: *const Self) []const u8 {
            return b.bytes[0..b.len];
        }
        pub fn setText(b: *Self, t: []const u8) void {
            const n = truncateUtf8(t, capacity);
            @memcpy(b.bytes[0..n], t[0..n]);
            b.len = n;
            b.cursor = n;
            b.anchor = null;
        }
        pub fn clear(b: *Self) void {
            b.len = 0;
            b.cursor = 0;
            b.anchor = null;
        }
        pub fn selection(b: *const Self) ?[2]usize {
            const a = b.anchor orelse return null;
            if (a == b.cursor) return null;
            return .{ @min(a, b.cursor), @max(a, b.cursor) };
        }
        pub fn selectAll(b: *Self) void {
            b.anchor = 0;
            b.cursor = b.len;
        }
        fn deleteRange(b: *Self, s: usize, e: usize) void {
            std.mem.copyForwards(u8, b.bytes[s .. b.len - (e - s)], b.bytes[e..b.len]);
            b.len -= e - s;
            b.cursor = s;
            b.anchor = null;
        }
        fn deleteSelection(b: *Self) bool {
            const sel = b.selection() orelse return false;
            b.deleteRange(sel[0], sel[1]);
            return true;
        }
        pub fn codepoints(b: *const Self) usize {
            return std.unicode.utf8CountCodepoints(b.text()) catch b.len;
        }
        /// Inserts as much of `t` as fits (never splits a codepoint). Returns bytes inserted.
        pub fn insert(b: *Self, t: []const u8) usize {
            _ = b.deleteSelection();
            var room = capacity - b.len;
            if (b.max_codepoints) |mx| {
                const have = b.codepoints();
                if (have >= mx) return 0;
                room = @min(room, byteLenOfCodepoints(t, mx - have));
            }
            const n = truncateUtf8(t, room);
            std.mem.copyBackwards(u8, b.bytes[b.cursor + n .. b.len + n], b.bytes[b.cursor..b.len]);
            @memcpy(b.bytes[b.cursor .. b.cursor + n], t[0..n]);
            b.len += n;
            b.cursor += n;
            return n;
        }
        pub fn backspace(b: *Self) void {
            if (b.deleteSelection() or b.cursor == 0) return;
            b.deleteRange(prevBoundary(b.text(), b.cursor), b.cursor);
        }
        pub fn delete(b: *Self) void {
            if (b.deleteSelection() or b.cursor >= b.len) return;
            const c = b.cursor;
            b.deleteRange(c, nextBoundary(b.text(), c));
        }
        pub fn deleteWordBack(b: *Self) void {
            if (b.deleteSelection()) return;
            const c = b.cursor;
            b.deleteRange(wordLeft(b.text(), c), c);
        }
        pub const Move = enum { left, right, word_left, word_right, home, end };
        pub fn move(b: *Self, m: Move, extend: bool) void {
            if (extend) {
                if (b.anchor == null) b.anchor = b.cursor;
            } else if (b.selection()) |sel| {
                b.anchor = null;
                b.cursor = if (m == .left or m == .word_left or m == .home) sel[0] else sel[1];
                if (m == .left or m == .right) return;
            } else b.anchor = null;
            const t = b.text();
            b.cursor = switch (m) {
                .left => prevBoundary(t, b.cursor),
                .right => nextBoundary(t, b.cursor),
                .word_left => wordLeft(t, b.cursor),
                .word_right => wordRight(t, b.cursor),
                .home => 0,
                .end => b.len,
            };
        }
    };
}

pub fn truncateUtf8(t: []const u8, max: usize) usize {
    if (t.len <= max) return t.len;
    var n = max;
    while (n > 0 and (t[n] & 0xC0) == 0x80) n -= 1;
    return n;
}
fn byteLenOfCodepoints(t: []const u8, cps: usize) usize {
    var i: usize = 0;
    var k: usize = 0;
    while (i < t.len and k < cps) : (k += 1) i = nextBoundary(t, i);
    return i;
}
pub fn prevBoundary(t: []const u8, i: usize) usize {
    if (i == 0) return 0;
    var j = i - 1;
    while (j > 0 and (t[j] & 0xC0) == 0x80) j -= 1;
    return j;
}
pub fn nextBoundary(t: []const u8, i: usize) usize {
    if (i >= t.len) return t.len;
    var j = i + 1;
    while (j < t.len and (t[j] & 0xC0) == 0x80) j += 1;
    return j;
}
fn isWord(c: u8) bool {
    return std.ascii.isAlphanumeric(c) or c == '_' or c >= 0x80;
}
fn wordLeft(t: []const u8, i: usize) usize {
    var j = i;
    while (j > 0 and !isWord(t[j - 1])) j -= 1;
    while (j > 0 and isWord(t[j - 1])) j -= 1;
    return j;
}
fn wordRight(t: []const u8, i: usize) usize {
    var j = i;
    while (j < t.len and !isWord(t[j])) j += 1;
    while (j < t.len and isWord(t[j])) j += 1;
    return j;
}

test "utf8-safe editing" {
    var b = TextBuffer(16).init("añb");
    b.move(.left, false);
    b.backspace(); // removes ñ (2 bytes)
    try std.testing.expectEqualStrings("ab", b.text());
    _ = b.insert("ç");
    try std.testing.expectEqualStrings("açb", b.text());
    b.selectAll();
    _ = b.insert("x");
    try std.testing.expectEqualStrings("x", b.text());
}

test "capacity never splits codepoints and max_codepoints" {
    var b = TextBuffer(4){};
    try std.testing.expectEqual(@as(usize, 4), b.insert("ñññ")); // 6 bytes → 2 cps
    try std.testing.expectEqualStrings("ññ", b.text());
    var c = TextBuffer(32){ .max_codepoints = 3 };
    _ = c.insert("hello");
    try std.testing.expectEqualStrings("hel", c.text());
}

test "word movement and deletion" {
    var b = TextBuffer(64).init("hello brave world");
    b.deleteWordBack();
    try std.testing.expectEqualStrings("hello brave ", b.text());
    b.move(.word_left, false);
    try std.testing.expectEqual(@as(usize, 6), b.cursor);
    b.move(.end, true);
    try std.testing.expectEqual([2]usize{ 6, 12 }, b.selection().?);
}
