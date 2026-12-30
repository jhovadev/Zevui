//! Code Block — line-numbered, lightweight syntax tokenizer (Zig, JSON, shell, generic C-like),
//! highlighted lines, copy via Clipboard port. No regex engine or grammar dependencies.
const std = @import("std");
const ports = @import("../../core/ports.zig");

pub const Lang = enum { plain, zig, json, shell, c_like };
pub const TokKind = enum { plain, keyword, string, comment, number, builtin, type_name, punct };
pub const Token = struct { kind: TokKind, start: u32, len: u32 };

const zig_kw = [_][]const u8{ "const", "var", "fn", "pub", "return", "if", "else", "while", "for", "switch", "struct", "enum", "union", "try", "catch", "defer", "errdefer", "comptime", "inline", "break", "continue", "orelse", "and", "or", "test", "error", "null", "undefined", "true", "false" };
const c_kw = [_][]const u8{ "const", "let", "var", "function", "return", "if", "else", "while", "for", "switch", "case", "class", "struct", "enum", "import", "from", "export", "new", "null", "true", "false", "def", "async", "await" };
const sh_kw = [_][]const u8{ "if", "then", "else", "fi", "for", "do", "done", "case", "esac", "echo", "export", "set", "call" };

fn isKw(lang: Lang, w: []const u8) bool {
    const list: []const []const u8 = switch (lang) {
        .zig => &zig_kw,
        .c_like => &c_kw,
        .shell => &sh_kw,
        .json => &.{ "true", "false", "null" },
        .plain => &.{},
    };
    for (list) |k| if (std.mem.eql(u8, k, w)) return true;
    return false;
}

/// Tokenizes ONE line. Multi-line strings/comments are not tracked (documented limitation).
pub fn tokenizeLine(lang: Lang, line: []const u8, out: []Token) []Token {
    var n: usize = 0;
    var i: usize = 0;
    while (i < line.len and n < out.len) {
        const c = line[i];
        const start = i;
        var kind: TokKind = .plain;
        if (lang == .plain) {
            i = line.len;
        } else if ((lang == .zig or lang == .c_like) and c == '/' and i + 1 < line.len and line[i + 1] == '/') {
            kind = .comment;
            i = line.len;
        } else if (lang == .shell and (c == '#' or (c == ':' and i + 1 < line.len and line[i + 1] == ':') or (std.ascii.startsWithIgnoreCase(line[i..], "rem ") and i == 0))) {
            kind = .comment;
            i = line.len;
        } else if (c == '"' or c == '\'') {
            kind = .string;
            i += 1;
            while (i < line.len and line[i] != c) : (i += 1) {
                if (line[i] == '\\') i += 1;
            }
            i = @min(i + 1, line.len);
        } else if (std.ascii.isDigit(c)) {
            kind = .number;
            while (i < line.len and (std.ascii.isAlphanumeric(line[i]) or line[i] == '.' or line[i] == '_')) i += 1;
        } else if (c == '@' and lang == .zig) {
            kind = .builtin;
            i += 1;
            while (i < line.len and (std.ascii.isAlphanumeric(line[i]) or line[i] == '_')) i += 1;
        } else if (std.ascii.isAlphabetic(c) or c == '_') {
            while (i < line.len and (std.ascii.isAlphanumeric(line[i]) or line[i] == '_')) i += 1;
            const w = line[start..i];
            kind = if (isKw(lang, w)) .keyword else if (std.ascii.isUpper(w[0]) and lang != .shell) .type_name else .plain;
        } else if (std.ascii.isWhitespace(c)) {
            while (i < line.len and std.ascii.isWhitespace(line[i])) i += 1;
        } else {
            kind = .punct;
            i += 1;
        }
        // merge adjacent plain tokens
        if (n > 0 and kind == .plain and out[n - 1].kind == .plain) {
            out[n - 1].len += @intCast(i - start);
        } else {
            out[n] = .{ .kind = kind, .start = @intCast(start), .len = @intCast(i - start) };
            n += 1;
        }
    }
    return out[0..n];
}

pub const Options = struct { lang: Lang = .plain, line_numbers: bool = true, wrap: bool = false, highlight: []const u32 = &.{}, title: ?[]const u8 = null };

pub fn lineCount(src: []const u8) usize {
    if (src.len == 0) return 1;
    return std.mem.count(u8, src, "\n") + @intFromBool(src[src.len - 1] != '\n');
}
/// Digits needed for the gutter.
pub fn gutterDigits(src: []const u8) usize {
    var n = lineCount(src);
    var d: usize = 1;
    while (n >= 10) : (n /= 10) d += 1;
    return d;
}
pub fn isHighlighted(o: Options, line_no: u32) bool {
    return std.mem.indexOfScalar(u32, o.highlight, line_no) != null;
}

pub const Copy = struct {
    copied_at: ?u64 = null,
    pub fn copy(c: *Copy, cb: ?ports.Clipboard, src: []const u8, now: u64) bool {
        const clip = cb orelse return false;
        if (!clip.set(src)) return false;
        c.copied_at = now;
        return true;
    }
    /// "Copied" feedback for 2 s.
    pub fn showCopied(c: Copy, now: u64) bool {
        return if (c.copied_at) |t| now - t < 2000 else false;
    }
};

test "zig tokenizer" {
    var buf: [32]Token = undefined;
    const line = "const x: u32 = @intCast(42); // hi";
    const toks = tokenizeLine(.zig, line, &buf);
    try std.testing.expectEqual(TokKind.keyword, toks[0].kind);
    var saw_builtin = false;
    var saw_num = false;
    for (toks) |t| {
        if (t.kind == .builtin) saw_builtin = true;
        if (t.kind == .number) saw_num = true;
    }
    try std.testing.expect(saw_builtin and saw_num);
    try std.testing.expectEqual(TokKind.comment, toks[toks.len - 1].kind);
    try std.testing.expectEqual(@as(usize, 2), gutterDigits("1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n"));
}

test "strings with escapes and copy port" {
    var buf: [8]Token = undefined;
    const toks = tokenizeLine(.json, "\"a\\\"b\": 1", &buf);
    try std.testing.expectEqual(@as(u32, 6), toks[0].len);
    const Fake = struct {
        last: []const u8 = "",
        fn get(_: *anyopaque, b: []u8) []const u8 {
            return b[0..0];
        }
        fn set(ctx: *anyopaque, t: []const u8) bool {
            const self: *@This() = @ptrCast(@alignCast(ctx));
            self.last = t;
            return true;
        }
    };
    var f = Fake{};
    var c = Copy{};
    try std.testing.expect(c.copy(.{ .ctx = &f, .getFn = Fake.get, .setFn = Fake.set }, "x", 10));
    try std.testing.expect(c.showCopied(1000) and !c.showCopied(3000));
    try std.testing.expectEqualStrings("x", f.last);
}
