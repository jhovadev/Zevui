//! Message — shared between general components and AI Elements. A typed message model with
//! parts (text, reasoning summary, tool call, citation, source, attachment), status, branches
//! (regenerated versions) and actions. Composition: Avatar + Bubble + Typography + parts.
const std = @import("std");

pub const Role = enum { user, assistant, system, tool };
pub const Status = enum { pending, streaming, complete, failed, cancelled };

pub const Part = union(enum) {
    text: []const u8,
    /// User-facing reasoning SUMMARY supplied explicitly by the app (never private chain-of-thought).
    reasoning_summary: []const u8,
    tool_call: u32, // id into the app's tool-call store (see ai/tool.zig)
    citation: u16, // index into sources
    source: u16,
    attachment: u16,
    code: struct { lang: []const u8, body: []const u8 },
};

pub const Message = struct {
    id: u64,
    role: Role,
    parts: []const Part,
    status: Status = .complete,
    author: []const u8 = "",
    created_ms: u64 = 0,
    /// Regenerations: `branch` of `branches` (1-based display).
    branch: u16 = 0,
    branches: u16 = 1,

    pub fn plainText(m: Message, buf: []u8) []const u8 {
        var n: usize = 0;
        for (m.parts) |p| switch (p) {
            .text => |t| {
                if (n > 0 and n < buf.len) {
                    buf[n] = '\n';
                    n += 1;
                }
                const k = @min(t.len, buf.len - n);
                @memcpy(buf[n .. n + k], t[0..k]);
                n += k;
            },
            else => {},
        };
        return buf[0..n];
    }
    pub fn isFromUser(m: Message) bool {
        return m.role == .user;
    }
    pub fn canRetry(m: Message) bool {
        return m.role == .assistant and (m.status == .failed or m.status == .complete or m.status == .cancelled);
    }
    pub fn showCursor(m: Message) bool {
        return m.status == .streaming;
    }
};

pub const Action = enum { copy, retry, edit, like, dislike, branch_prev, branch_next };

pub fn actionsFor(m: Message, out: []Action) []Action {
    var n: usize = 0;
    const add = struct {
        fn f(o: []Action, k: *usize, a: Action) void {
            if (k.* < o.len) {
                o[k.*] = a;
                k.* += 1;
            }
        }
    }.f;
    if (m.status == .streaming or m.status == .pending) return out[0..0];
    add(out, &n, .copy);
    if (m.role == .user) add(out, &n, .edit);
    if (m.canRetry()) add(out, &n, .retry);
    if (m.role == .assistant and m.status == .complete) {
        add(out, &n, .like);
        add(out, &n, .dislike);
    }
    if (m.branches > 1) {
        if (m.branch > 0) add(out, &n, .branch_prev);
        if (m.branch + 1 < m.branches) add(out, &n, .branch_next);
    }
    return out[0..n];
}

test "message text and actions" {
    const parts = [_]Part{ .{ .text = "Hola" }, .{ .citation = 0 }, .{ .text = "mundo" } };
    const m = Message{ .id = 1, .role = .assistant, .parts = &parts, .branch = 1, .branches = 3 };
    var b: [64]u8 = undefined;
    try std.testing.expectEqualStrings("Hola\nmundo", m.plainText(&b));
    var ab: [8]Action = undefined;
    const acts = actionsFor(m, &ab);
    try std.testing.expectEqual(@as(usize, 6), acts.len);
    const s = Message{ .id = 2, .role = .assistant, .parts = &parts, .status = .streaming };
    try std.testing.expectEqual(@as(usize, 0), actionsFor(s, &ab).len);
    try std.testing.expect(s.showCursor());
}
