//! Toast — notification queue (Sonner-like): types, durations, pause on hover / window blur,
//! max visible with stacking, dedupe by id, actions, dismissal and promise-style updates.
const std = @import("std");
const style = @import("../../core/style.zig");

pub const Kind = enum { default, success, info, warning, @"error", loading };

pub const Toast = struct {
    id: u32 = 0, // 0 = auto-assign
    kind: Kind = .default,
    title: []const u8,
    description: []const u8 = "",
    action: ?[]const u8 = null,
    duration_ms: ?u32 = 4000, // null = sticky (loading defaults to sticky)
    remaining_ms: u32 = 0,
    created_ms: u64 = 0,
};

pub fn Toaster(comptime cap: usize) type {
    return struct {
        const Self = @This();
        items: [cap]Toast = undefined,
        len: usize = 0,
        next_id: u32 = 1,
        paused: bool = false,
        max_visible: usize = 3,
        last_ms: ?u64 = null,

        pub fn push(s: *Self, t_in: Toast, now: u64) u32 {
            var t = t_in;
            if (t.id == 0) {
                t.id = s.next_id;
                s.next_id += 1;
            }
            if (t.kind == .loading) t.duration_ms = null;
            t.remaining_ms = t.duration_ms orelse 0;
            t.created_ms = now;
            for (s.items[0..s.len]) |*x| if (x.id == t.id) {
                x.* = t; // update in place (promise resolve / dedupe)
                return t.id;
            };
            if (s.len == cap) s.removeAt(0); // drop oldest
            s.items[s.len] = t;
            s.len += 1;
            return t.id;
        }
        /// Promise pattern: loading → success/error with the same id.
        pub fn resolve(s: *Self, id: u32, kind: Kind, title: []const u8, now: u64) void {
            _ = s.push(.{ .id = id, .kind = kind, .title = title }, now);
        }
        fn removeAt(s: *Self, i: usize) void {
            std.mem.copyForwards(Toast, s.items[i .. s.len - 1], s.items[i + 1 .. s.len]);
            s.len -= 1;
        }
        pub fn dismiss(s: *Self, id: u32) bool {
            for (s.items[0..s.len], 0..) |x, i| if (x.id == id) {
                s.removeAt(i);
                return true;
            };
            return false;
        }
        /// Only visible toasts count down; hover/blur pauses all.
        pub fn tick(s: *Self, now: u64) void {
            const dt: u32 = if (s.last_ms) |l| @intCast(@min(now -| l, std.math.maxInt(u32))) else 0;
            s.last_ms = now;
            if (s.paused or dt == 0) return;
            var i: usize = 0;
            const first_visible = s.len -| s.max_visible;
            while (i < s.len) {
                const t = &s.items[i];
                if (i >= first_visible and t.duration_ms != null) {
                    if (t.remaining_ms <= dt) {
                        s.removeAt(i);
                        continue;
                    }
                    t.remaining_ms -= dt;
                }
                i += 1;
            }
        }
        /// Newest first, capped to max_visible; `stack_index` 0 is front.
        pub fn visible(s: *const Self) []const Toast {
            return s.items[s.len -| s.max_visible..s.len];
        }
    };
}

pub fn tone(k: Kind) style.Tone {
    return switch (k) {
        .default, .loading => .neutral,
        .success => .success,
        .info => .info,
        .warning => .warning,
        .@"error" => .destructive,
    };
}

test "toast lifetimes, pause, promise, overflow" {
    var t = Toaster(4){};
    const a = t.push(.{ .title = "Saved", .kind = .success, .duration_ms = 1000 }, 0);
    const l = t.push(.{ .title = "Uploading...", .kind = .loading }, 0);
    t.tick(0);
    t.paused = true;
    t.tick(5000);
    try std.testing.expectEqual(@as(usize, 2), t.len);
    t.paused = false;
    t.tick(5001);
    t.tick(6100);
    try std.testing.expectEqual(@as(usize, 1), t.len); // success expired, loading sticky
    t.resolve(l, .@"error", "Upload failed", 6100);
    try std.testing.expectEqual(Kind.@"error", t.items[0].kind);
    try std.testing.expect(!t.dismiss(a));
    for (0..5) |_| _ = t.push(.{ .title = "x" }, 7000);
    try std.testing.expectEqual(@as(usize, 4), t.len);
    try std.testing.expectEqual(@as(usize, 3), t.visible().len);
}
