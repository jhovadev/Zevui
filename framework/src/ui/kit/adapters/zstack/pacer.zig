//! zstack-pacer bindings: debounced search queries, hover intent and throttled resize.
const std = @import("std");
const f = @import("zstack_foundation");
const pacer = @import("zstack_pacer_lite");

pub const max_query = 128;

/// Fixed-capacity query snapshot so debounced args never alias a mutable input buffer.
pub const Query = struct {
    buf: [max_query]u8 = undefined,
    len: u8 = 0,
    pub fn from(s: []const u8) Query {
        var q: Query = .{};
        const n: u8 = @intCast(@min(s.len, max_query));
        @memcpy(q.buf[0..n], s[0..n]);
        q.len = n;
        return q;
    }
    pub fn slice(q: *const Query) []const u8 {
        return q.buf[0..q.len];
    }
};

pub const OnQuery = struct { ctx: *anyopaque, f: *const fn (ctx: *anyopaque, q: []const u8) void };

/// Debounced search input for command palette, combobox and data-table filters.
pub const DebouncedSearch = struct {
    d: pacer.Debouncer(Query),
    on_commit: OnQuery,
    committed: Query = .{},

    pub fn init(self: *DebouncedSearch, sched: f.Scheduler, wait_ms: u64, on_commit: OnQuery) void {
        self.* = .{ .d = pacer.Debouncer(Query).init(sched, .{ .wait_ns = wait_ms * std.time.ns_per_ms }, self, run), .on_commit = on_commit };
    }
    fn run(ctx: *anyopaque, q: Query) void {
        const self: *DebouncedSearch = @ptrCast(@alignCast(ctx));
        self.committed = q;
        self.on_commit.f(self.on_commit.ctx, self.committed.slice());
    }
    pub fn input(self: *DebouncedSearch, text: []const u8) !void {
        try self.d.maybeExecute(Query.from(text));
    }
    /// Enter key: commit immediately.
    pub fn flush(self: *DebouncedSearch) void {
        self.d.flush();
    }
    pub fn cancel(self: *DebouncedSearch) void {
        self.d.cancel();
    }
    pub fn pending(self: *const DebouncedSearch) bool {
        return self.d.is_pending;
    }
};

/// Hover intent for tooltip / hover-card: opens after `open_ms`, cancels on leave.
pub const HoverIntent = struct {
    d: pacer.Debouncer(u64),
    open_target: ?u64 = null,

    pub fn init(self: *HoverIntent, sched: f.Scheduler, open_ms: u64) void {
        self.* = .{ .d = pacer.Debouncer(u64).init(sched, .{ .wait_ns = open_ms * std.time.ns_per_ms }, self, run) };
    }
    fn run(ctx: *anyopaque, id: u64) void {
        const self: *HoverIntent = @ptrCast(@alignCast(ctx));
        self.open_target = id;
    }
    pub fn enter(self: *HoverIntent, id: u64) !void {
        if (self.open_target != null and self.open_target.? == id) return;
        try self.d.maybeExecute(id);
    }
    pub fn leave(self: *HoverIntent) void {
        self.d.cancel();
        self.open_target = null;
    }
    pub fn isOpen(self: *const HoverIntent, id: u64) bool {
        return self.open_target != null and self.open_target.? == id;
    }
};

pub const Size = struct { w: f32, h: f32 };
pub const OnResize = struct { ctx: *anyopaque, f: *const fn (ctx: *anyopaque, s: Size) void };

/// Throttled resize relayout (leading + trailing so the final size always lands).
pub const ResizeThrottle = struct {
    t: pacer.Throttler(Size),
    on_resize: OnResize,

    pub fn init(self: *ResizeThrottle, sched: f.Scheduler, wait_ms: u64, on_resize: OnResize) void {
        self.* = .{ .t = pacer.Throttler(Size).init(sched, .{ .wait_ns = wait_ms * std.time.ns_per_ms }, self, run), .on_resize = on_resize };
    }
    fn run(ctx: *anyopaque, s: Size) void {
        const self: *ResizeThrottle = @ptrCast(@alignCast(ctx));
        self.on_resize.f(self.on_resize.ctx, s);
    }
    pub fn resize(self: *ResizeThrottle, s: Size) !void {
        try self.t.maybeExecute(s);
    }
    pub fn cancel(self: *ResizeThrottle) void {
        self.t.cancel();
    }
};

const tt = std.testing;

test "debounced search commits once per burst on virtual time (no sleeps)" {
    var vs = f.VirtualScheduler.init(tt.allocator);
    defer vs.deinit();
    const Sink = struct {
        n: usize = 0,
        last: [max_query]u8 = undefined,
        len: usize = 0,
        fn on(ctx: *anyopaque, q: []const u8) void {
            const s: *@This() = @ptrCast(@alignCast(ctx));
            s.n += 1;
            @memcpy(s.last[0..q.len], q);
            s.len = q.len;
        }
    };
    var sink: Sink = .{};
    var search: DebouncedSearch = undefined;
    search.init(vs.scheduler(), 150, .{ .ctx = &sink, .f = Sink.on });
    defer search.cancel();
    var buf: [8]u8 = undefined;
    for ("button", 0..) |_, i| {
        @memcpy(buf[0 .. i + 1], "button"[0 .. i + 1]);
        try search.input(buf[0 .. i + 1]);
        vs.advanceMs(40);
    }
    @memset(&buf, 'z'); // the caller's buffer mutates; the committed query must not
    try tt.expectEqual(@as(usize, 0), sink.n);
    vs.advanceMs(150);
    try tt.expectEqual(@as(usize, 1), sink.n);
    try tt.expectEqualStrings("button", sink.last[0..sink.len]);
    try search.input("x");
    search.flush();
    try tt.expectEqual(@as(usize, 2), sink.n);
    try tt.expectEqual(@as(usize, 0), vs.pendingCount());
}

test "hover intent opens after the delay and cancels on leave" {
    var vs = f.VirtualScheduler.init(tt.allocator);
    defer vs.deinit();
    var h: HoverIntent = undefined;
    h.init(vs.scheduler(), 500);
    try h.enter(7);
    vs.advanceMs(300);
    h.leave();
    vs.advanceMs(1000);
    try tt.expect(!h.isOpen(7));
    try h.enter(7);
    vs.advanceMs(500);
    try tt.expect(h.isOpen(7));
}

test "resize throttle delivers leading and trailing sizes" {
    var vs = f.VirtualScheduler.init(tt.allocator);
    defer vs.deinit();
    const Sink = struct {
        n: usize = 0,
        last: Size = .{ .w = 0, .h = 0 },
        fn on(ctx: *anyopaque, s: Size) void {
            const self: *@This() = @ptrCast(@alignCast(ctx));
            self.n += 1;
            self.last = s;
        }
    };
    var sink: Sink = .{};
    var r: ResizeThrottle = undefined;
    r.init(vs.scheduler(), 32, .{ .ctx = &sink, .f = Sink.on });
    defer r.cancel();
    var w: f32 = 800;
    while (w < 900) : (w += 10) {
        try r.resize(.{ .w = w, .h = 600 });
        vs.advanceMs(4);
    }
    vs.advanceMs(100);
    try tt.expect(sink.n >= 2 and sink.n <= 4);
    try tt.expectEqual(@as(f32, 890), sink.last.w);
}
