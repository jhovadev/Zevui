//! Queue — pending items (queued prompts / todo items) with sections, reorder, remove,
//! mark done, and "send next" dequeue.
const std = @import("std");

pub const Item = struct { id: u32, text: []const u8, done: bool = false, section: u8 = 0 };

pub fn Queue(comptime cap: usize) type {
    return struct {
        const Self = @This();
        items: [cap]Item = undefined,
        len: usize = 0,
        next_id: u32 = 1,

        pub fn push(q: *Self, text: []const u8, section: u8) error{Full}!u32 {
            if (q.len == cap) return error.Full;
            q.items[q.len] = .{ .id = q.next_id, .text = text, .section = section };
            q.len += 1;
            q.next_id += 1;
            return q.next_id - 1;
        }
        fn find(q: *const Self, id: u32) ?usize {
            for (q.items[0..q.len], 0..) |it, i| if (it.id == id) return i;
            return null;
        }
        pub fn remove(q: *Self, id: u32) bool {
            const i = q.find(id) orelse return false;
            std.mem.copyForwards(Item, q.items[i .. q.len - 1], q.items[i + 1 .. q.len]);
            q.len -= 1;
            return true;
        }
        pub fn moveUp(q: *Self, id: u32) void {
            const i = q.find(id) orelse return;
            if (i > 0) std.mem.swap(Item, &q.items[i], &q.items[i - 1]);
        }
        pub fn moveDown(q: *Self, id: u32) void {
            const i = q.find(id) orelse return;
            if (i + 1 < q.len) std.mem.swap(Item, &q.items[i], &q.items[i + 1]);
        }
        pub fn toggleDone(q: *Self, id: u32) void {
            const i = q.find(id) orelse return;
            q.items[i].done = !q.items[i].done;
        }
        /// Dequeues the first not-done item.
        pub fn popNext(q: *Self) ?Item {
            for (q.items[0..q.len]) |it| if (!it.done) {
                _ = q.remove(it.id);
                return it;
            };
            return null;
        }
        pub fn pending(q: *const Self) usize {
            var n: usize = 0;
            for (q.items[0..q.len]) |it| n += @intFromBool(!it.done);
            return n;
        }
    };
}

test "queue ops" {
    var q = Queue(4){};
    const a = try q.push("first", 0);
    const b = try q.push("second", 0);
    q.moveUp(b);
    try std.testing.expectEqualStrings("second", q.items[0].text);
    q.toggleDone(b);
    try std.testing.expectEqual(a, q.popNext().?.id);
    try std.testing.expectEqual(@as(usize, 0), q.pending());
    _ = try q.push("c", 1);
    _ = try q.push("d", 1);
    _ = try q.push("e", 1);
    try std.testing.expectError(error.Full, q.push("f", 1));
}
