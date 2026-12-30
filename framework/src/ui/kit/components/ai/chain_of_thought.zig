//! Chain of Thought — step-by-step *progress display* of an agent's visible work (searching,
//! reading, deciding), built from app-provided, user-facing step summaries. It does not and
//! must not expose hidden model reasoning.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const StepStatus = enum { pending, active, complete, failed };
pub const Step = struct {
    label: []const u8,
    status: StepStatus = .pending,
    detail: []const u8 = "",
    icon: []const u8 = "dot",
    /// Optional chips (e.g. visited sources) shown under the step.
    results: []const []const u8 = &.{},
};

pub const State = struct {
    d: Disclosure = Disclosure.init(true),

    pub fn active(steps: []const Step) ?usize {
        for (steps, 0..) |s, i| if (s.status == .active) return i;
        return null;
    }
    pub fn done(steps: []const Step) usize {
        var n: usize = 0;
        for (steps) |s| n += @intFromBool(s.status == .complete);
        return n;
    }
    /// Connector line between i and i+1 is "filled" when step i is complete.
    pub fn connectorFilled(steps: []const Step, i: usize) bool {
        return i + 1 < steps.len and steps[i].status == .complete;
    }
    pub fn header(steps: []const Step, buf: []u8) []const u8 {
        if (active(steps)) |i| return steps[i].label;
        return std.fmt.bufPrint(buf, "Completed {d} of {d} steps", .{ done(steps), steps.len }) catch "";
    }
};

test "chain of thought progress" {
    const steps = [_]Step{
        .{ .label = "Searching docs", .status = .complete, .results = &.{ "ui.shadcn.com", "github.com" } },
        .{ .label = "Reading component API", .status = .active },
        .{ .label = "Drafting answer" },
    };
    var b: [48]u8 = undefined;
    try std.testing.expectEqualStrings("Reading component API", State.header(&steps, &b));
    try std.testing.expect(State.connectorFilled(&steps, 0) and !State.connectorFilled(&steps, 1));
}
