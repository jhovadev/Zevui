//! Plan — agent plan card: title, description, ordered steps with status, progress,
//! streaming state and collapse.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const StepStatus = enum { todo, in_progress, done, skipped, failed };
pub const Step = struct { title: []const u8, status: StepStatus = .todo, note: []const u8 = "" };

pub const State = struct {
    d: Disclosure = Disclosure.init(true),
    streaming: bool = false,

    pub fn progress(steps: []const Step) f32 {
        if (steps.len == 0) return 0;
        var done: f32 = 0;
        var total: f32 = 0;
        for (steps) |s| {
            if (s.status == .skipped) continue;
            total += 1;
            if (s.status == .done) done += 1;
        }
        return if (total == 0) 1 else done / total;
    }
    pub fn current(steps: []const Step) ?usize {
        for (steps, 0..) |s, i| if (s.status == .in_progress) return i;
        for (steps, 0..) |s, i| if (s.status == .todo) return i;
        return null;
    }
    pub fn failed(steps: []const Step) bool {
        for (steps) |s| if (s.status == .failed) return true;
        return false;
    }
    pub fn summary(steps: []const Step, buf: []u8) []const u8 {
        var done: usize = 0;
        for (steps) |s| done += @intFromBool(s.status == .done);
        return std.fmt.bufPrint(buf, "{d}/{d} steps", .{ done, steps.len }) catch "";
    }
};

test "plan progress ignores skipped" {
    const steps = [_]Step{ .{ .title = "Audit", .status = .done }, .{ .title = "Implement", .status = .in_progress }, .{ .title = "Docs", .status = .skipped } };
    try std.testing.expectApproxEqAbs(@as(f32, 0.5), State.progress(&steps), 1e-6);
    try std.testing.expectEqual(@as(?usize, 1), State.current(&steps));
    var b: [16]u8 = undefined;
    try std.testing.expectEqualStrings("1/3 steps", State.summary(&steps, &b));
}
