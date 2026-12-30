//! Alert Dialog — interrupting confirmation. Outside click never dismisses; Escape = cancel;
//! initial focus on the least destructive action (Cancel); returns a typed result.
const std = @import("std");
const modal = @import("../../primitives/modal.zig");

pub const Result = enum { pending, confirmed, cancelled };
pub const Options = struct { destructive: bool = false, confirm_label: []const u8 = "Continue", cancel_label: []const u8 = "Cancel" };

pub const State = struct {
    m: modal.Modal = .{ .policy = modal.Policy.alert, .focus_count = 2 },
    result: Result = .pending,

    pub fn open(s: *State) void {
        s.m.show();
        s.result = .pending;
        s.m.focus_index = 0; // 0 = Cancel, 1 = Action
    }
    pub fn escape(s: *State) void {
        if (s.m.requestClose(.escape)) s.result = .cancelled;
    }
    pub fn outside(s: *State) void {
        _ = s.m.requestClose(.outside); // ignored by policy
    }
    pub fn cancel(s: *State) void {
        if (s.m.requestClose(.cancel)) s.result = .cancelled;
    }
    pub fn confirm(s: *State) void {
        if (s.m.requestClose(.confirm)) s.result = .confirmed;
    }
    /// Enter activates the focused button.
    pub fn enter(s: *State) void {
        if (s.m.focus_index == 0) s.cancel() else s.confirm();
    }
    /// Consumes the result once (adapter reacts a single time).
    pub fn take(s: *State) Result {
        defer if (s.result != .pending) {
            s.result = .pending;
        };
        return s.result;
    }
};

test "alert dialog semantics" {
    var s = State{};
    s.open();
    s.outside();
    try std.testing.expect(s.m.isOpen());
    s.enter(); // focus starts on Cancel
    try std.testing.expectEqual(Result.cancelled, s.take());
    try std.testing.expectEqual(Result.pending, s.take());
    s.open();
    _ = s.m.tab(false);
    s.enter();
    try std.testing.expectEqual(Result.confirmed, s.take());
}
