//! Task — collapsible task with sub-items (each may reference files), status and progress.
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const ItemStatus = enum { pending, running, done, failed };
pub const Item = struct { text: []const u8, status: ItemStatus = .pending, file: []const u8 = "" };

pub const State = struct { d: Disclosure = Disclosure.init(true) };

pub fn status(items: []const Item) ItemStatus {
    var all_done = items.len > 0;
    for (items) |it| {
        if (it.status == .failed) return .failed;
        if (it.status == .running) return .running;
        if (it.status != .done) all_done = false;
    }
    return if (all_done) .done else .pending;
}
pub fn fileCount(items: []const Item) usize {
    var n: usize = 0;
    for (items) |it| n += @intFromBool(it.file.len > 0);
    return n;
}

test "task status" {
    const a = [_]Item{ .{ .text = "Read", .status = .done, .file = "a.zig" }, .{ .text = "Edit", .status = .running } };
    try std.testing.expectEqual(ItemStatus.running, status(&a));
    try std.testing.expectEqual(@as(usize, 1), fileCount(&a));
    try std.testing.expectEqual(ItemStatus.pending, status(&.{}));
}
