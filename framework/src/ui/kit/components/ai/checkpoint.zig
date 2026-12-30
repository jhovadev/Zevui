//! Checkpoint — restorable markers in a conversation/agent run; restore truncates via the
//! owner (e.g. Chat.truncate) after confirmation.
const std = @import("std");

pub const Checkpoint = struct { label: []const u8, message_count: usize, created_ms: u64 };

pub fn List(comptime cap: usize) type {
    return struct {
        const Self = @This();
        items: [cap]Checkpoint = undefined,
        len: usize = 0,
        pending_restore: ?usize = null,

        pub fn create(s: *Self, label: []const u8, message_count: usize, now: u64) void {
            if (s.len == cap) {
                std.mem.copyForwards(Checkpoint, s.items[0 .. cap - 1], s.items[1..cap]);
                s.len -= 1;
            }
            s.items[s.len] = .{ .label = label, .message_count = message_count, .created_ms = now };
            s.len += 1;
        }
        /// First click asks for confirmation; second confirms. Returns message count to keep.
        pub fn restore(s: *Self, i: usize) ?usize {
            if (s.pending_restore != i) {
                s.pending_restore = i;
                return null;
            }
            s.pending_restore = null;
            const keep = s.items[i].message_count;
            s.len = i + 1; // later checkpoints are invalidated
            return keep;
        }
        pub fn cancel(s: *Self) void {
            s.pending_restore = null;
        }
        /// Index of the checkpoint to draw after message `m` (if any).
        pub fn after(s: *const Self, m: usize) ?usize {
            for (s.items[0..s.len], 0..) |c, i| if (c.message_count == m + 1) return i;
            return null;
        }
    };
}

test "checkpoint restore requires confirmation" {
    var l = List(4){};
    l.create("Before refactor", 4, 0);
    l.create("After tests", 8, 1);
    try std.testing.expectEqual(@as(?usize, null), l.restore(0));
    try std.testing.expectEqual(@as(?usize, 4), l.restore(0));
    try std.testing.expectEqual(@as(usize, 1), l.len);
    try std.testing.expectEqual(@as(?usize, 0), l.after(3));
}
