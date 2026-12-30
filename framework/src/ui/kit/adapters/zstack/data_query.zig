//! Opt-in (`-Denable_zstack_data=true`): zstack-query status -> data_binding states.
const std = @import("std");
const q = @import("zstack_query");
const binding = @import("data_binding.zig");

pub fn stateOf(s: q.QueryState, rows: usize) binding.State {
    return binding.classify(s.data != null, rows, s.fetch_status == .fetching, s.status == .error_state);
}

test "query states classify for the data surfaces" {
    try std.testing.expectEqual(binding.State.loading, stateOf(.{ .fetch_status = .fetching }, 0));
    try std.testing.expectEqual(binding.State.failed, stateOf(.{ .status = .error_state }, 0));
    try std.testing.expectEqual(binding.State.ready, stateOf(.{ .status = .success, .data = .{ .int_val = 1 } }, 4));
}
