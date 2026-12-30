//! UiRuntime: links zstack-store atoms to UI redraw invalidation.
//! Frames are requested only when a watched atom changes or a one-shot transition runs,
//! so an idle UI performs zero redraws.
const std = @import("std");
const store = @import("zstack_store");

pub const Invalidator = struct {
    ctx: ?*anyopaque = null,
    request: *const fn (ctx: ?*anyopaque) void,
};

pub const UiRuntime = struct {
    sys: store.ReactiveSystem,
    invalidator: ?Invalidator = null,
    dirty: bool = false,
    active_transitions: u32 = 0,
    redraws_requested: u64 = 0,

    /// In-place init: watchers keep a pointer to this runtime.
    pub fn init(self: *UiRuntime, gpa: std.mem.Allocator, invalidator: ?Invalidator) void {
        self.* = .{ .sys = store.ReactiveSystem.init(gpa), .invalidator = invalidator };
    }
    pub fn deinit(self: *UiRuntime) void {
        self.sys.deinit();
    }

    pub fn Watch(comptime T: type) type {
        return struct {
            sub: store.Subscription(T) = .{},
            fn onNext(ctx: *anyopaque, _: T) void {
                const rt: *UiRuntime = @ptrCast(@alignCast(ctx));
                rt.invalidate();
            }
            /// Subscribes `atom`; the watch must outlive the subscription (unwatch before free).
            pub fn start(w: *@This(), rt: *UiRuntime, atom: *store.Atom(T)) void {
                atom.subscribe(&w.sub, rt, onNext);
            }
            pub fn stop(w: *@This()) void {
                w.sub.unsubscribe();
            }
        };
    }

    pub fn invalidate(self: *UiRuntime) void {
        if (self.dirty) return; // coalesce: at most one pending frame
        self.dirty = true;
        self.redraws_requested += 1;
        if (self.invalidator) |inv| inv.request(inv.ctx);
    }
    pub fn beginTransition(self: *UiRuntime) void {
        self.active_transitions += 1;
        self.invalidate();
    }
    pub fn endTransition(self: *UiRuntime) void {
        self.active_transitions -|= 1;
    }
    /// Called by the host loop: true when another frame must be produced.
    pub fn needsFrame(self: *const UiRuntime) bool {
        return self.dirty or self.active_transitions > 0;
    }
    pub fn frameDone(self: *UiRuntime) void {
        self.dirty = false;
    }
};

test "idle runtime requests zero frames; atom changes coalesce into one redraw" {
    var rt: UiRuntime = undefined;
    rt.init(std.testing.allocator, null);
    defer rt.deinit();
    var count = store.Atom(u32).init(&rt.sys, 0);
    var w: UiRuntime.Watch(u32) = .{};
    w.start(&rt, &count);
    defer w.stop();
    for (0..100) |_| {
        try std.testing.expect(!rt.needsFrame());
        rt.frameDone();
    }
    try std.testing.expectEqual(@as(u64, 0), rt.redraws_requested);
    count.set(1);
    count.set(2);
    count.set(2);
    try std.testing.expect(rt.needsFrame());
    try std.testing.expectEqual(@as(u64, 1), rt.redraws_requested);
    rt.frameDone();
    try std.testing.expect(!rt.needsFrame());
    rt.beginTransition();
    rt.frameDone();
    try std.testing.expect(rt.needsFrame());
    rt.endTransition();
    try std.testing.expect(!rt.needsFrame());
}
