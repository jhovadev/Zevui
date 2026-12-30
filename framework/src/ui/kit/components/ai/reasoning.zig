//! Reasoning — collapsible panel for an app-supplied, user-facing reasoning SUMMARY.
//! Never displays private model reasoning. Auto-opens while streaming and auto-closes once
//! when finished; shows "Thinking…" / "Thought for N seconds".
const std = @import("std");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;

pub const State = struct {
    d: Disclosure = .{},
    streaming: bool = false,
    started_ms: ?u64 = null,
    duration_ms: ?u64 = null,
    auto_closed: bool = false,
    user_toggled: bool = false,

    pub fn begin(s: *State, now: u64) void {
        s.streaming = true;
        s.started_ms = now;
        s.duration_ms = null;
        if (!s.user_toggled) _ = s.d.set(true);
    }
    pub fn finish(s: *State, now: u64) void {
        s.streaming = false;
        if (s.started_ms) |st| s.duration_ms = now - st;
    }
    /// Call per frame: closes once, `close_delay_ms` after finishing.
    pub fn update(s: *State, now: u64, close_delay_ms: u64) void {
        if (s.streaming or s.auto_closed or s.user_toggled) return;
        const st = s.started_ms orelse return;
        const dur = s.duration_ms orelse return;
        if (now >= st + dur + close_delay_ms) {
            _ = s.d.set(false);
            s.auto_closed = true;
        }
    }
    pub fn toggle(s: *State) void {
        s.user_toggled = true;
        s.d.toggle();
    }
    pub fn header(s: State, buf: []u8) []const u8 {
        if (s.streaming) return "Thinking...";
        const ms = s.duration_ms orelse return "Reasoning";
        const secs = @max(1, (ms + 500) / 1000);
        return std.fmt.bufPrint(buf, "Thought for {d} second{s}", .{ secs, if (secs == 1) "" else "s" }) catch "";
    }
};

test "auto open/close once" {
    var s = State{};
    s.begin(0);
    try std.testing.expect(s.d.open);
    s.finish(4200);
    s.update(4300, 1000);
    try std.testing.expect(s.d.open);
    s.update(5300, 1000);
    try std.testing.expect(!s.d.open);
    var b: [32]u8 = undefined;
    try std.testing.expectEqualStrings("Thought for 4 seconds", s.header(&b));
    s.toggle();
    s.update(9000, 0);
    try std.testing.expect(s.d.open);
}
