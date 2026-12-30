//! Field — label + control + description + error, with declarative validation rules and
//! touched/dirty tracking (errors appear after blur or submit, not while first typing).
const std = @import("std");

pub const Rule = union(enum) {
    required,
    min_len: usize,
    max_len: usize,
    email,
    digits,
    pattern_prefix: []const u8,
    range: struct { min: f64, max: f64 },
};

pub const Error = struct { rule: std.meta.Tag(Rule), message: []const u8 };

pub fn check(rules: []const Rule, v: []const u8) ?Error {
    const len = std.unicode.utf8CountCodepoints(v) catch v.len;
    for (rules) |r| switch (r) {
        .required => if (std.mem.trim(u8, v, " \t").len == 0) return .{ .rule = .required, .message = "This field is required." },
        .min_len => |m| if (v.len > 0 and len < m) return .{ .rule = .min_len, .message = "Too short." },
        .max_len => |m| if (len > m) return .{ .rule = .max_len, .message = "Too long." },
        .email => if (v.len > 0 and !isEmail(v)) return .{ .rule = .email, .message = "Enter a valid email address." },
        .digits => for (v) |c| if (!std.ascii.isDigit(c)) return .{ .rule = .digits, .message = "Digits only." },
        .pattern_prefix => |p| if (v.len > 0 and !std.mem.startsWith(u8, v, p)) return .{ .rule = .pattern_prefix, .message = "Invalid format." },
        .range => |rg| if (v.len > 0) {
            const x = std.fmt.parseFloat(f64, v) catch return .{ .rule = .range, .message = "Enter a number." };
            if (x < rg.min or x > rg.max) return .{ .rule = .range, .message = "Out of range." };
        },
    };
    return null;
}

fn isEmail(v: []const u8) bool {
    const at = std.mem.indexOfScalar(u8, v, '@') orelse return false;
    if (at == 0 or std.mem.indexOfScalarPos(u8, v, at + 1, '@') != null) return false;
    const dom = v[at + 1 ..];
    const dot = std.mem.lastIndexOfScalar(u8, dom, '.') orelse return false;
    return dot > 0 and dot + 2 <= dom.len and std.mem.indexOfScalar(u8, v, ' ') == null;
}

pub const State = struct {
    touched: bool = false,
    dirty: bool = false,
    submitted: bool = false,
    err: ?Error = null,

    pub fn change(s: *State, rules: []const Rule, v: []const u8) void {
        s.dirty = true;
        // once an error is visible, re-validate live so it clears as the user fixes it
        if (s.showError()) s.err = check(rules, v);
    }
    pub fn blur(s: *State, rules: []const Rule, v: []const u8) void {
        s.touched = true;
        s.err = check(rules, v);
    }
    pub fn submit(s: *State, rules: []const Rule, v: []const u8) bool {
        s.submitted = true;
        s.err = check(rules, v);
        return s.err == null;
    }
    pub fn showError(s: State) bool {
        return s.err != null and (s.touched or s.submitted);
    }
};

test "validation timing and rules" {
    const rules = [_]Rule{ .required, .email };
    var s = State{};
    s.change(&rules, "a");
    try std.testing.expect(!s.showError());
    s.blur(&rules, "a");
    try std.testing.expectEqual(std.meta.Tag(Rule).email, s.err.?.rule);
    s.change(&rules, "a@b.pe");
    try std.testing.expect(!s.showError());
    try std.testing.expect(!s.submit(&rules, ""));
    try std.testing.expect(check(&.{.{ .range = .{ .min = 1, .max = 5 } }}, "7") != null);
    try std.testing.expect(check(&.{ .digits, .{ .min_len = 8 } }, "12345678") == null);
}
