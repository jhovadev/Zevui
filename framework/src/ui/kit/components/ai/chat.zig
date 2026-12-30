//! Chat — composition of Message + Message Scroller + Prompt Input over a chat store.
//! Text is kept in one growable pool (explicit allocator); streaming appends deltas without
//! per-token allocations once capacity is reached. No networking/LLM included.
const std = @import("std");
const Allocator = std.mem.Allocator;
const message = @import("../data_display/message.zig");
const scroller = @import("../data_display/message_scroller.zig");
const prompt = @import("prompt_input.zig");

pub const Entry = struct { role: message.Role, start: u32, len: u32, status: message.Status };

pub const Chat = struct {
    pool: std.ArrayList(u8) = .empty,
    entries: std.ArrayList(Entry) = .empty,
    status: prompt.ChatStatus = .ready,
    scroll: scroller.State = .{},
    next_id: u64 = 1,

    pub fn deinit(c: *Chat, gpa: Allocator) void {
        c.pool.deinit(gpa);
        c.entries.deinit(gpa);
        c.scroll.deinit(gpa);
    }
    fn add(c: *Chat, gpa: Allocator, role: message.Role, body: []const u8, st: message.Status) !void {
        const start: u32 = @intCast(c.pool.items.len);
        try c.pool.appendSlice(gpa, body);
        try c.entries.append(gpa, .{ .role = role, .start = start, .len = @intCast(body.len), .status = st });
    }
    /// User sends: appends user message + pending assistant placeholder.
    pub fn send(c: *Chat, gpa: Allocator, body: []const u8) !void {
        if (c.status == .streaming or c.status == .submitted) return error.Busy;
        try c.add(gpa, .user, body, .complete);
        try c.add(gpa, .assistant, "", .pending);
        c.status = .submitted;
        c.scroll.scroll.pinned = true; // sending always jumps to latest
    }
    /// Streaming delta for the last assistant message. Text must be appended to the end of
    /// the pool, which holds because only the last message streams.
    pub fn delta(c: *Chat, gpa: Allocator, chunk: []const u8) !void {
        const last = &c.entries.items[c.entries.items.len - 1];
        std.debug.assert(last.role == .assistant and last.start + last.len == c.pool.items.len);
        try c.pool.appendSlice(gpa, chunk);
        last.len += @intCast(chunk.len);
        last.status = .streaming;
        c.status = .streaming;
    }
    pub fn finish(c: *Chat, ok: bool) void {
        const last = &c.entries.items[c.entries.items.len - 1];
        last.status = if (ok) .complete else .failed;
        c.status = if (ok) .ready else .@"error";
    }
    pub fn stop(c: *Chat) void {
        if (c.status != .streaming and c.status != .submitted) return;
        c.entries.items[c.entries.items.len - 1].status = .cancelled;
        c.status = .ready;
    }
    /// Retry: drop the last assistant message text and re-submit.
    pub fn retry(c: *Chat) void {
        const last = &c.entries.items[c.entries.items.len - 1];
        if (last.role != .assistant) return;
        c.pool.shrinkRetainingCapacity(last.start);
        last.len = 0;
        last.status = .pending;
        c.status = .submitted;
    }
    /// Truncate to `n` messages (Checkpoint restore).
    pub fn truncate(c: *Chat, n: usize) void {
        if (n >= c.entries.items.len) return;
        c.pool.shrinkRetainingCapacity(c.entries.items[n].start);
        c.entries.shrinkRetainingCapacity(n);
        c.status = .ready;
    }
    pub fn text(c: *const Chat, i: usize) []const u8 {
        const e = c.entries.items[i];
        return c.pool.items[e.start .. e.start + e.len];
    }
    /// Message view for rendering; `parts` is caller scratch.
    pub fn view(c: *const Chat, i: usize, parts: *[1]message.Part) message.Message {
        const e = c.entries.items[i];
        parts[0] = .{ .text = c.text(i) };
        return .{ .id = i + 1, .role = e.role, .parts = parts, .status = e.status };
    }
    pub fn len(c: *const Chat) usize {
        return c.entries.items.len;
    }
};

test "chat send, stream, stop, retry, truncate — leak checked" {
    const gpa = std.testing.allocator;
    var c = Chat{};
    defer c.deinit(gpa);
    try c.send(gpa, "¿Qué es DVUI?");
    try std.testing.expectError(error.Busy, c.send(gpa, "again"));
    try c.delta(gpa, "Una librería ");
    try c.delta(gpa, "immediate-mode.");
    c.finish(true);
    try std.testing.expectEqualStrings("Una librería immediate-mode.", c.text(1));
    var parts: [1]message.Part = undefined;
    try std.testing.expect(c.view(1, &parts).canRetry());
    c.retry();
    try std.testing.expectEqual(@as(usize, 0), c.text(1).len);
    try c.delta(gpa, "x");
    c.stop();
    try std.testing.expectEqual(message.Status.cancelled, c.entries.items[1].status);
    try c.send(gpa, "next");
    c.truncate(2);
    try std.testing.expectEqual(@as(usize, 2), c.len());
    try std.testing.expectEqual(prompt.ChatStatus.ready, c.status);
}
