//! Questionnaire — multi-step form/survey: typed questions (single, multiple, text, rating,
//! yes/no), required validation per step, conditional skip, progress and review.
const std = @import("std");

pub const QKind = enum { single, multiple, text, rating, yes_no };
pub const Question = struct {
    prompt: []const u8,
    kind: QKind,
    options: []const []const u8 = &.{},
    required: bool = true,
    max_rating: u8 = 5,
    /// Show only if question `when_q` has answer value `when_v` (single/yes_no/rating index).
    when_q: ?u16 = null,
    when_v: u16 = 0,
};
pub const Answer = union(enum) { none, choice: u16, choices: u64, text: []const u8, rating: u8, yes_no: bool };

pub fn State(comptime max_q: usize) type {
    return struct {
        const Self = @This();
        answers: [max_q]Answer = @splat(.none),
        current: usize = 0,
        finished: bool = false,
        error_at: ?usize = null,

        pub fn applies(s: *const Self, qs: []const Question, i: usize) bool {
            const q = qs[i];
            const w = q.when_q orelse return true;
            return switch (s.answers[w]) {
                .choice => |c| c == q.when_v,
                .yes_no => |b| @intFromBool(b) == q.when_v,
                .rating => |r| r == q.when_v,
                else => false,
            };
        }
        pub fn answered(a: Answer) bool {
            return switch (a) {
                .none => false,
                .choices => |b| b != 0,
                .text => |t| std.mem.trim(u8, t, " ").len > 0,
                else => true,
            };
        }
        pub fn answer(s: *Self, a: Answer) void {
            s.answers[s.current] = a;
            s.error_at = null;
        }
        pub fn toggleChoice(s: *Self, opt: u6) void {
            const cur: u64 = switch (s.answers[s.current]) {
                .choices => |b| b,
                else => 0,
            };
            s.answers[s.current] = .{ .choices = cur ^ (@as(u64, 1) << opt) };
        }
        /// Next applicable question; blocks on unanswered required.
        pub fn next(s: *Self, qs: []const Question) bool {
            if (qs[s.current].required and !answered(s.answers[s.current])) {
                s.error_at = s.current;
                return false;
            }
            var i = s.current + 1;
            while (i < qs.len and !s.applies(qs, i)) : (i += 1) s.answers[i] = .none;
            if (i >= qs.len) s.finished = true else s.current = i;
            return true;
        }
        pub fn back(s: *Self, qs: []const Question) void {
            s.finished = false;
            var i = s.current;
            while (i > 0) {
                i -= 1;
                if (s.applies(qs, i)) {
                    s.current = i;
                    return;
                }
            }
        }
        /// Progress over applicable questions only.
        pub fn progress(s: *const Self, qs: []const Question) f32 {
            var total: f32 = 0;
            var done: f32 = 0;
            for (qs, 0..) |_, i| if (s.applies(qs, i)) {
                total += 1;
                if (answered(s.answers[i])) done += 1;
            };
            return if (total == 0) 1 else done / total;
        }
    };
}

test "branching survey" {
    const qs = [_]Question{
        .{ .prompt = "Do you use Zig?", .kind = .yes_no },
        .{ .prompt = "Which version?", .kind = .single, .options = &.{ "0.15", "0.16", "0.17" }, .when_q = 0, .when_v = 1 },
        .{ .prompt = "Rate DVUI", .kind = .rating },
        .{ .prompt = "Comments", .kind = .text, .required = false },
    };
    var s = State(4){};
    try std.testing.expect(!s.next(&qs));
    try std.testing.expectEqual(@as(?usize, 0), s.error_at);
    s.answer(.{ .yes_no = false });
    try std.testing.expect(s.next(&qs));
    try std.testing.expectEqual(@as(usize, 2), s.current); // skipped version question
    s.answer(.{ .rating = 4 });
    _ = s.next(&qs);
    _ = s.next(&qs); // optional
    try std.testing.expect(s.finished);
    try std.testing.expectApproxEqAbs(@as(f32, 2.0 / 3.0), s.progress(&qs), 1e-6);
    s.back(&qs);
    try std.testing.expectEqual(@as(usize, 2), s.current);
}
