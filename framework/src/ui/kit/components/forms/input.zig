//! Input — single-line text field: types (text/password/number/email/search), placeholder,
//! clearable, max length, numeric clamping, and IME-safe UTF-8 editing via TextBuffer.
const std = @import("std");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;
const style = @import("../../core/style.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Type = enum { text, password, number, email, search, url };
pub const Options = struct {
    type: Type = .text,
    placeholder: []const u8 = "",
    disabled: bool = false,
    readonly: bool = false,
    clearable: bool = false,
    min: ?f64 = null,
    max: ?f64 = null,
    step: f64 = 1,
};

pub fn State(comptime cap: usize) type {
    return struct {
        const Self = @This();
        buf: TextBuffer(cap) = .{},
        focused: bool = false,
        revealed: bool = false, // password eye toggle
        dirty: bool = false,

        pub fn text(s: *const Self) []const u8 {
            return s.buf.text();
        }
        /// Typed input filtered by type: number accepts digits, sign, one decimal point.
        pub fn typeText(s: *Self, o: Options, t: []const u8) usize {
            if (o.disabled or o.readonly) return 0;
            if (o.type == .number) {
                for (t) |c| {
                    const ok = std.ascii.isDigit(c) or (c == '-' and s.buf.cursor == 0 and std.mem.indexOfScalar(u8, s.text(), '-') == null) or ((c == '.' or c == ',') and std.mem.indexOfAny(u8, s.text(), ".,") == null);
                    if (!ok) return 0;
                }
            }
            const n = s.buf.insert(t);
            s.dirty = s.dirty or n > 0;
            return n;
        }
        pub fn clear(s: *Self) void {
            s.buf.clear();
            s.dirty = true;
        }
        pub fn number(s: *const Self) ?f64 {
            var tmp: [64]u8 = undefined;
            const t = s.text();
            if (t.len == 0 or t.len > tmp.len) return null;
            for (t, 0..) |c, i| tmp[i] = if (c == ',') '.' else c;
            return std.fmt.parseFloat(f64, tmp[0..t.len]) catch null;
        }
        /// Arrow Up/Down on number inputs.
        pub fn stepBy(s: *Self, o: Options, dir: i8) void {
            var v = (s.number() orelse 0) + o.step * @as(f64, @floatFromInt(dir));
            if (o.min) |m| v = @max(v, m);
            if (o.max) |m| v = @min(v, m);
            var b: [64]u8 = undefined;
            s.buf.setText(std.fmt.bufPrint(&b, "{d}", .{v}) catch return);
            s.dirty = true;
        }
        /// What the adapter should draw: masked bullets for passwords.
        pub fn display(s: *const Self, o: Options, out: []u8) []const u8 {
            if (o.type != .password or s.revealed) return s.text();
            // ASCII mask: the embedded DVUI font has no U+2022 bullet.
            const n = @min(s.buf.codepoints(), out.len);
            @memset(out[0..n], '*');
            return out[0..n];
        }
        pub fn showClear(s: *const Self, o: Options) bool {
            return (o.clearable or o.type == .search) and s.text().len > 0 and !o.disabled;
        }
    };
}

pub fn paint(t: *const Tokens, o: Options, i: style.Interaction) style.Paint {
    var x = i;
    x.disabled = i.disabled or o.disabled;
    return style.field(t, x);
}

test "number filtering, stepping, password mask" {
    var s = State(32){};
    const o = Options{ .type = .number, .min = 0, .max = 10, .step = 2.5 };
    _ = s.typeText(o, "9");
    try std.testing.expectEqual(@as(usize, 0), s.typeText(o, "a"));
    s.stepBy(o, 1);
    try std.testing.expectEqualStrings("10", s.text());
    s.stepBy(o, -1);
    try std.testing.expectEqual(@as(?f64, 7.5), s.number());
    var p = State(16){};
    _ = p.typeText(.{ .type = .password }, "ñ12");
    var mb: [64]u8 = undefined;
    try std.testing.expectEqualStrings("***", p.display(.{ .type = .password }, &mb));
    try std.testing.expect(p.showClear(.{ .clearable = true }));
}
