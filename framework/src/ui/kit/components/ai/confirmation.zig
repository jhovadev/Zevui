//! Confirmation — human-in-the-loop approval for a tool action: request → approve/deny
//! (with optional reason) → resolved display. "Always allow" scoped per tool name.
const std = @import("std");

pub const Decision = enum { pending, approved, denied };

pub const Request = struct {
    tool: []const u8,
    summary: []const u8,
    risk: enum { low, medium, high } = .medium,
    decision: Decision = .pending,
    reason: []const u8 = "",
};

pub const Policy = struct {
    always_allow: [16][]const u8 = undefined,
    len: usize = 0,
    pub fn allows(p: Policy, tool: []const u8) bool {
        for (p.always_allow[0..p.len]) |t| if (std.mem.eql(u8, t, tool)) return true;
        return false;
    }
    pub fn add(p: *Policy, tool: []const u8) void {
        if (p.allows(tool) or p.len == p.always_allow.len) return;
        p.always_allow[p.len] = tool;
        p.len += 1;
    }
};

/// Auto-resolves if policy allows (never for high risk).
pub fn open(r: *Request, p: Policy) void {
    if (r.risk != .high and p.allows(r.tool)) r.decision = .approved;
}
pub fn approve(r: *Request, p: *Policy, always: bool) void {
    if (r.decision != .pending) return;
    r.decision = .approved;
    if (always and r.risk != .high) p.add(r.tool);
}
pub fn deny(r: *Request, reason: []const u8) void {
    if (r.decision != .pending) return;
    r.decision = .denied;
    r.reason = reason;
}
/// The primary (default-focused) button: Deny for high risk, Approve otherwise.
pub fn defaultFocusApprove(r: Request) bool {
    return r.risk != .high;
}

test "approval flow" {
    var p = Policy{};
    var r = Request{ .tool = "write_file", .summary = "Write src/a.zig" };
    open(&r, p);
    try std.testing.expectEqual(Decision.pending, r.decision);
    approve(&r, &p, true);
    var r2 = Request{ .tool = "write_file", .summary = "again" };
    open(&r2, p);
    try std.testing.expectEqual(Decision.approved, r2.decision);
    var r3 = Request{ .tool = "write_file", .summary = "rm -rf", .risk = .high };
    open(&r3, p);
    try std.testing.expectEqual(Decision.pending, r3.decision);
    deny(&r3, "Too risky");
    try std.testing.expect(!defaultFocusApprove(r3));
}
