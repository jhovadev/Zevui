//! Input OTP — N slots, one char each: charset filtering, auto-advance, backspace-to-previous,
//! arrow navigation, paste distribution, separators and completion callback signal.
const std = @import("std");

pub const Charset = enum { digits, alnum, any };

pub fn Otp(comptime n: usize) type {
    return struct {
        const Self = @This();
        slots: [n]u8 = @splat(0),
        active: usize = 0,
        charset: Charset = .digits,
        /// Visual groups, e.g. {3,3} draws a separator after slot 3.
        groups: []const u8 = &.{},

        fn accepts(s: Self, c: u8) bool {
            return switch (s.charset) {
                .digits => std.ascii.isDigit(c),
                .alnum => std.ascii.isAlphanumeric(c),
                .any => c >= 0x20 and c < 0x7f,
            };
        }
        /// Returns true when this input completed the code.
        pub fn typeChar(s: *Self, c: u8) bool {
            if (!s.accepts(c)) return false;
            s.slots[s.active] = if (s.charset == .alnum) std.ascii.toUpper(c) else c;
            if (s.active + 1 < n) s.active += 1;
            return s.complete();
        }
        pub fn backspace(s: *Self) void {
            if (s.slots[s.active] != 0) {
                s.slots[s.active] = 0;
            } else if (s.active > 0) {
                s.active -= 1;
                s.slots[s.active] = 0;
            }
        }
        pub fn left(s: *Self) void {
            s.active -|= 1;
        }
        pub fn right(s: *Self) void {
            // cannot move past the first empty slot
            if (s.active + 1 < n and s.slots[s.active] != 0) s.active += 1;
        }
        /// Paste: strips separators/spaces, fills from the active slot. Returns completion.
        pub fn paste(s: *Self, text: []const u8) bool {
            for (text) |c| {
                if (c == ' ' or c == '-') continue;
                if (!s.accepts(c)) return false; // reject whole paste on invalid char
            }
            for (text) |c| {
                if (c == ' ' or c == '-') continue;
                s.slots[s.active] = if (s.charset == .alnum) std.ascii.toUpper(c) else c;
                if (s.active + 1 >= n) break;
                s.active += 1;
            }
            return s.complete();
        }
        pub fn complete(s: Self) bool {
            for (s.slots) |c| if (c == 0) return false;
            return true;
        }
        pub fn value(s: *const Self) []const u8 {
            var k: usize = 0;
            while (k < n and s.slots[k] != 0) k += 1;
            return s.slots[0..k];
        }
        pub fn separatorAfter(s: Self, i: usize) bool {
            var acc: usize = 0;
            for (s.groups) |gsz| {
                acc += gsz;
                if (acc == i + 1 and acc < n) return true;
            }
            return false;
        }
        pub fn reset(s: *Self) void {
            s.slots = @splat(0);
            s.active = 0;
        }
    };
}

test "otp flow" {
    var o = Otp(6){ .groups = &.{ 3, 3 } };
    try std.testing.expect(!o.typeChar('x'));
    _ = o.typeChar('1');
    _ = o.typeChar('2');
    o.backspace(); // slot 2 empty → go back and clear 1
    try std.testing.expectEqualStrings("1", o.value());
    try std.testing.expect(o.paste("23-456 7"));
    try std.testing.expectEqualStrings("123456", o.value());
    try std.testing.expect(o.separatorAfter(2) and !o.separatorAfter(5));
    o.reset();
    try std.testing.expect(!o.paste("12a"));
    try std.testing.expectEqual(@as(usize, 0), o.value().len);
}
