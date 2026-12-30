//! Tool — presentation of one tool invocation: lifecycle state, status badge, typed
//! input/output payloads, error, duration; collapsible (auto-opens on error/approval).
const std = @import("std");
const style = @import("../../core/style.zig");
const Disclosure = @import("../../primitives/disclosure.zig").Disclosure;
const fmt = @import("../../primitives/format.zig");

pub const Phase = enum { input_streaming, input_available, approval_requested, approval_denied, running, output_available, output_error };

pub const Call = struct {
    id: u32,
    name: []const u8,
    phase: Phase = .input_streaming,
    input: []const u8 = "", // usually JSON text, shown in a Code Block
    output: []const u8 = "",
    error_text: []const u8 = "",
    started_ms: u64 = 0,
    finished_ms: ?u64 = null,
};

pub fn statusLabel(p: Phase) []const u8 {
    return switch (p) {
        .input_streaming => "Pending",
        .input_available, .running => "Running",
        .approval_requested => "Awaiting approval",
        .approval_denied => "Denied",
        .output_available => "Completed",
        .output_error => "Error",
    };
}
pub fn statusTone(p: Phase) style.Tone {
    return switch (p) {
        .input_streaming, .input_available, .running => .info,
        .approval_requested => .warning,
        .approval_denied, .output_error => .destructive,
        .output_available => .success,
    };
}
pub fn isTerminal(p: Phase) bool {
    return p == .output_available or p == .output_error or p == .approval_denied;
}

pub const View = struct {
    d: Disclosure = .{},
    user_toggled: bool = false,
    /// Auto-open on states needing attention unless the user already chose.
    pub fn sync(v: *View, c: Call) void {
        if (v.user_toggled) return;
        _ = v.d.set(c.phase == .output_error or c.phase == .approval_requested);
    }
    pub fn toggle(v: *View) void {
        v.user_toggled = true;
        v.d.toggle();
    }
};

pub fn durationLabel(c: Call, now_ms: u64, buf: []u8) []const u8 {
    const end = c.finished_ms orelse now_ms;
    return fmt.duration(end -| c.started_ms, buf);
}

/// Valid transitions (guards against out-of-order stream events).
pub fn advance(c: *Call, to: Phase, now_ms: u64) bool {
    const ok = switch (c.phase) {
        .input_streaming => to == .input_available or to == .approval_requested or to == .output_error,
        .input_available => to == .running or to == .output_available or to == .output_error or to == .approval_requested,
        .approval_requested => to == .running or to == .approval_denied,
        .running => to == .output_available or to == .output_error,
        else => false,
    };
    if (!ok) return false;
    c.phase = to;
    if (isTerminal(to)) c.finished_ms = now_ms;
    return true;
}

test "tool lifecycle" {
    var c = Call{ .id = 1, .name = "search_files", .started_ms = 100 };
    var v = View{};
    try std.testing.expect(advance(&c, .approval_requested, 200));
    v.sync(c);
    try std.testing.expect(v.d.open);
    try std.testing.expect(!advance(&c, .output_available, 300));
    try std.testing.expect(advance(&c, .running, 300));
    try std.testing.expect(advance(&c, .output_available, 2600));
    var b: [16]u8 = undefined;
    try std.testing.expectEqualStrings("2.5s", durationLabel(c, 9999, &b));
    try std.testing.expectEqual(style.Tone.success, statusTone(c.phase));
}
