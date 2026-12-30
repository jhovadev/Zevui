//! Test Results — suites/tests summary: counts by status, pass rate, duration, filter,
//! failures-first ordering, and per-test error detail (rendered with Stack Trace).
const std = @import("std");
const fmt = @import("../../primitives/format.zig");

pub const Status = enum { passed, failed, skipped, running };
pub const Test = struct { name: []const u8, status: Status, duration_ms: u64 = 0, err: []const u8 = "" };
pub const Suite = struct { name: []const u8, tests: []const Test };

pub const Summary = struct { passed: usize = 0, failed: usize = 0, skipped: usize = 0, running: usize = 0, duration_ms: u64 = 0 };

pub fn summarize(suites: []const Suite) Summary {
    var s = Summary{};
    for (suites) |su| for (su.tests) |t| {
        switch (t.status) {
            .passed => s.passed += 1,
            .failed => s.failed += 1,
            .skipped => s.skipped += 1,
            .running => s.running += 1,
        }
        s.duration_ms += t.duration_ms;
    };
    return s;
}
pub fn total(s: Summary) usize {
    return s.passed + s.failed + s.skipped + s.running;
}
pub fn passRate(s: Summary) f32 {
    const ran = s.passed + s.failed;
    return if (ran == 0) 0 else @as(f32, @floatFromInt(s.passed)) / @as(f32, @floatFromInt(ran));
}
pub fn headline(s: Summary, buf: []u8) []const u8 {
    var d: [16]u8 = undefined;
    return std.fmt.bufPrint(buf, "{d} passed, {d} failed, {d} skipped · {s}", .{ s.passed, s.failed, s.skipped, fmt.duration(s.duration_ms, &d) }) catch "";
}
/// Indices of tests matching `filter` (null = all), failures first then source order.
pub fn ordered(tests: []const Test, filter: ?Status, out: []u32) []u32 {
    var n: usize = 0;
    for (0..2) |pass| for (tests, 0..) |t, i| {
        if (filter) |f| if (t.status != f) continue;
        const is_fail = t.status == .failed;
        if ((pass == 0) != is_fail or n >= out.len) continue;
        out[n] = @intCast(i);
        n += 1;
    };
    return out[0..n];
}

test "test results" {
    const tests = [_]Test{ .{ .name = "a", .status = .passed, .duration_ms = 1200 }, .{ .name = "b", .status = .failed, .duration_ms = 300, .err = "expected 1, found 0" }, .{ .name = "c", .status = .skipped } };
    const s = summarize(&.{.{ .name = "kit", .tests = &tests }});
    var b: [64]u8 = undefined;
    try std.testing.expectEqualStrings("1 passed, 1 failed, 1 skipped · 1.5s", headline(s, &b));
    try std.testing.expectApproxEqAbs(@as(f32, 0.5), passRate(s), 1e-6);
    var ob: [8]u32 = undefined;
    try std.testing.expectEqualSlices(u32, &.{ 1, 0, 2 }, ordered(&tests, null, &ob));
    try std.testing.expectEqual(@as(usize, 3), total(s));
}
