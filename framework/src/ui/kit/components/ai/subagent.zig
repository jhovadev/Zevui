//! Subagent — card for a delegated child agent: task, status, elapsed time, tool-call
//! counters (by phase), nested subagents depth and a final summary.
const std = @import("std");
const tool = @import("tool.zig");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;
const fmt = @import("../../primitives/format.zig");

pub const Status = enum { queued, running, waiting_approval, completed, failed, cancelled };
pub const Subagent = struct {
    name: []const u8,
    task: []const u8,
    status: Status = .queued,
    depth: u8 = 0,
    started_ms: ?u64 = null,
    ended_ms: ?u64 = null,
    summary: []const u8 = "",
};

pub fn statusLabel(s: Status) []const u8 {
    return switch (s) {
        .queued => "Queued",
        .running => "Running",
        .waiting_approval => "Awaiting approval",
        .completed => "Completed",
        .failed => "Failed",
        .cancelled => "Cancelled",
    };
}

pub const Counts = struct { total: usize = 0, running: usize = 0, failed: usize = 0, done: usize = 0, approval: usize = 0 };
pub fn counts(calls: []const tool.Call) Counts {
    var c = Counts{ .total = calls.len };
    for (calls) |x| switch (x.phase) {
        .output_available => c.done += 1,
        .output_error, .approval_denied => c.failed += 1,
        .approval_requested => c.approval += 1,
        else => c.running += 1,
    };
    return c;
}
/// Status derived from its tool calls when the agent itself is running.
pub fn derive(a: Subagent, calls: []const tool.Call) Status {
    if (a.status != .running) return a.status;
    return if (counts(calls).approval > 0) .waiting_approval else .running;
}
pub fn elapsed(a: Subagent, now: u64, buf: []u8) []const u8 {
    const st = a.started_ms orelse return "";
    return fmt.duration((a.ended_ms orelse now) - st, buf);
}
pub const State = struct { d: Disclosure = .{} };
/// Indentation for nested agents.
pub fn indent(a: Subagent) f32 {
    return @as(f32, @floatFromInt(a.depth)) * 16;
}

test "subagent" {
    const calls = [_]tool.Call{ .{ .id = 1, .name = "a", .phase = .output_available }, .{ .id = 2, .name = "b", .phase = .approval_requested } };
    const a = Subagent{ .name = "tester", .task = "run tests", .status = .running, .started_ms = 0, .depth = 1 };
    try std.testing.expectEqual(Status.waiting_approval, derive(a, &calls));
    try std.testing.expectEqual(@as(usize, 1), counts(&calls).done);
    var b: [16]u8 = undefined;
    try std.testing.expectEqualStrings("1m 5s", elapsed(a, 65_000, &b));
}
