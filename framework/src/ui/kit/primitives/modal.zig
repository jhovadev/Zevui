//! Modal lifecycle + dismiss policy + focus trap (Dialog, Alert Dialog, Sheet, Drawer, Command dialog).
const std = @import("std");
const Disclosure = @import("disclosure.zig").Disclosure;

pub const CloseReason = enum { escape, outside, close_button, confirm, cancel, programmatic };

pub const Policy = struct {
    close_on_escape: bool = true,
    close_on_outside: bool = true,
    /// Alert dialogs require an explicit choice.
    pub const alert: Policy = .{ .close_on_escape = true, .close_on_outside = false };
};

pub const Modal = struct {
    vis: Disclosure = .{},
    policy: Policy = .{},
    last_reason: ?CloseReason = null,
    /// Focus trap: index into the modal's focusable sequence.
    focus_index: usize = 0,
    focus_count: usize = 0,

    pub fn isOpen(m: Modal) bool {
        return m.vis.open;
    }
    pub fn show(m: *Modal) void {
        if (m.vis.set(true)) {
            m.last_reason = null;
            m.focus_index = 0;
        }
    }
    /// Returns true if the request was honored by policy.
    pub fn requestClose(m: *Modal, why: CloseReason) bool {
        if (!m.vis.open) return false;
        const allowed = switch (why) {
            .escape => m.policy.close_on_escape,
            .outside => m.policy.close_on_outside,
            else => true,
        };
        if (!allowed) return false;
        _ = m.vis.set(false);
        m.last_reason = why;
        return true;
    }
    /// Tab / Shift+Tab cycle inside the modal.
    pub fn tab(m: *Modal, backwards: bool) usize {
        if (m.focus_count == 0) return 0;
        m.focus_index = if (backwards) (m.focus_index + m.focus_count - 1) % m.focus_count else (m.focus_index + 1) % m.focus_count;
        return m.focus_index;
    }
};

test "policy and focus trap" {
    var m = Modal{ .policy = Policy.alert, .focus_count = 2 };
    m.show();
    try std.testing.expect(!m.requestClose(.outside));
    try std.testing.expectEqual(@as(usize, 1), m.tab(false));
    try std.testing.expectEqual(@as(usize, 0), m.tab(false));
    try std.testing.expectEqual(@as(usize, 1), m.tab(true));
    try std.testing.expect(m.requestClose(.cancel));
    try std.testing.expectEqual(CloseReason.cancel, m.last_reason.?);
}
