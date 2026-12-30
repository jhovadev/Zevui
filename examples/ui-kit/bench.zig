//! Benchmarks + allocation audit. Run: zig build bench -Doptimize=ReleaseFast
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("showcase/ctx.zig").Ctx;
const page_forms = @import("showcase/page_forms.zig");
const page_shell = @import("showcase/page_shell.zig");

/// Counts allocator calls (alloc/resize/remap/free) passing through to a child allocator.
const Counting = struct {
    child: std.mem.Allocator,
    allocs: usize = 0,
    resizes: usize = 0,
    frees: usize = 0,
    fn allocator(c: *Counting) std.mem.Allocator {
        return .{ .ptr = c, .vtable = &.{ .alloc = alloc, .resize = resize, .remap = remap, .free = free } };
    }
    fn alloc(p: *anyopaque, n: usize, a: std.mem.Alignment, r: usize) ?[*]u8 {
        const c: *Counting = @ptrCast(@alignCast(p));
        c.allocs += 1;
        return c.child.rawAlloc(n, a, r);
    }
    fn resize(p: *anyopaque, m: []u8, a: std.mem.Alignment, n: usize, r: usize) bool {
        const c: *Counting = @ptrCast(@alignCast(p));
        c.resizes += 1;
        return c.child.rawResize(m, a, n, r);
    }
    fn remap(p: *anyopaque, m: []u8, a: std.mem.Alignment, n: usize, r: usize) ?[*]u8 {
        const c: *Counting = @ptrCast(@alignCast(p));
        c.resizes += 1;
        return c.child.rawRemap(m, a, n, r);
    }
    fn free(p: *anyopaque, m: []u8, a: std.mem.Alignment, r: usize) void {
        const c: *Counting = @ptrCast(@alignCast(p));
        c.frees += 1;
        c.child.rawFree(m, a, r);
    }
};

const Row = struct { id: u32, name: [12]u8, city: []const u8, score: u32 };
fn rName(r: *const Row, _: []u8) []const u8 {
    return &r.name;
}
fn rCity(r: *const Row, _: []u8) []const u8 {
    return r.city;
}
fn rScore(r: *const Row, b: []u8) []const u8 {
    return std.fmt.bufPrint(b, "{d}", .{r.score}) catch "";
}
fn cScore(a: *const Row, b: *const Row) std.math.Order {
    return std.math.order(a.score, b.score);
}

fn nowNs(io: std.Io) i96 {
    return std.Io.Clock.awake.now(io).nanoseconds;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var counting = Counting{ .child = std.heap.page_allocator };
    const gpa = counting.allocator();
    var prng = std.Random.DefaultPrng.init(42);
    const rnd = prng.random();
    const mode = @import("builtin").mode;
    std.debug.print("Zevui UI Kit benchmarks · zig {s} · {s} · {s}\n", .{ @import("builtin").zig_version_string, @tagName(mode), @tagName(@import("builtin").cpu.arch) });

    // 1. Data Table: 100k rows, typed sort desc + text filter
    {
        const n = 100_000;
        const rows = try std.heap.page_allocator.alloc(Row, n);
        defer std.heap.page_allocator.free(rows);
        const cities = [_][]const u8{ "Lima", "Cusco", "Piura", "Arequipa", "Trujillo" };
        for (rows, 0..) |*r, i| {
            r.* = .{ .id = @intCast(i), .name = undefined, .city = cities[rnd.uintLessThan(usize, cities.len)], .score = rnd.uintLessThan(u32, 1_000_000) };
            for (&r.name) |*ch| ch.* = 'a' + rnd.uintLessThan(u8, 26);
        }
        const T = kit.data_display.data_table.DataTable(Row);
        const cols = [_]T.Column{ .{ .id = "name", .header = "Name", .text = rName }, .{ .id = "city", .header = "City", .text = rCity }, .{ .id = "score", .header = "Score", .text = rScore, .compare = cScore } };
        var dt = try T.init(gpa, rows, &cols);
        defer dt.deinit(gpa);
        const t0 = nowNs(io);
        try dt.toggleSort(gpa, 2, false);
        try dt.toggleSort(gpa, 2, false);
        const t1 = nowNs(io);
        try dt.setGlobalFilter(gpa, "lima");
        const t2 = nowNs(io);
        std.debug.print("data_table  rows={d}  sort(desc, typed)={d:.2} ms  filter+sort('lima' → {d})={d:.2} ms\n", .{ n, ms(t1 - t0), dt.view.items.len, ms(t2 - t1) });
    }
    // 2. Command palette fuzzy ranking over 10k entries
    {
        const n = 10_000;
        const entries = try std.heap.page_allocator.alloc(kit.navigation.command.Entry, n);
        defer std.heap.page_allocator.free(entries);
        const labels = try std.heap.page_allocator.alloc([16]u8, n);
        defer std.heap.page_allocator.free(labels);
        for (entries, labels) |*e, *l| {
            for (l) |*ch| ch.* = 'a' + rnd.uintLessThan(u8, 26);
            e.* = .{ .label = l };
        }
        var cmd = kit.navigation.command.Command(64){};
        _ = cmd.query.insert("opset");
        const iters = 50;
        const t0 = nowNs(io);
        for (0..iters) |_| cmd.update(entries);
        const t1 = nowNs(io);
        std.debug.print("command     entries={d}  query='opset'  update={d:.1} µs/op  hits={d}\n", .{ n, us(t1 - t0) / iters, cmd.results().len });
    }
    // 3. Message scroller: 100k variable-height items, window lookups
    {
        var s = kit.data_display.message_scroller.State{};
        defer s.deinit(gpa);
        const hs = try std.heap.page_allocator.alloc(f32, 100_000);
        defer std.heap.page_allocator.free(hs);
        for (hs) |*h| h.* = 40 + @as(f32, @floatFromInt(rnd.uintLessThan(u32, 200)));
        s.setViewport(700);
        try s.setHeights(gpa, hs, 8);
        const iters = 100_000;
        var acc: usize = 0;
        const t0 = nowNs(io);
        for (0..iters) |i| {
            s.scroll.scrollTo(@as(f32, @floatFromInt(i % 1000)) * 9_000);
            acc +%= s.window(2)[0];
        }
        const t1 = nowNs(io);
        std.debug.print("msg_scroller items=100000  window()={d:.1} ns/op  (chk {d})\n", .{ @as(f64, @floatFromInt(t1 - t0)) / iters, acc % 10 });
    }
    // 4. Calendar month grid + 42 day states
    {
        const o = kit.data_display.calendar.Options{ .mode = .range };
        var cs = kit.data_display.calendar.State.init(.{ .year = 2026, .month = 12, .day = 1 });
        _ = cs.select(o, .{ .year = 2026, .month = 12, .day = 3 });
        _ = cs.select(o, .{ .year = 2026, .month = 12, .day = 19 });
        const iters = 20_000;
        var sel: usize = 0;
        const t0 = nowNs(io);
        for (0..iters) |_| {
            const grid = cs.grid(o, 0);
            for (grid.cells) |d| sel += @intFromBool(cs.dayState(o, d, cs.month).in_range);
            cs.month = cs.month.addMonths(0);
        }
        const t1 = nowNs(io);
        std.debug.print("calendar    grid+42 dayState={d:.2} µs/month  (chk {d})\n", .{ us(t1 - t0) / iters, sel / iters });
    }
    // 5. Display list frames: allocation audit after warm-up
    {
        inline for (.{ .{ "forms", page_forms }, .{ "shell", page_shell } }) |pg| {
            var d = kit.render.display_list.DisplayList.init(gpa);
            defer d.deinit();
            const t = kit.Tokens.resolve(.{});
            const x = Ctx{ .d = &d, .t = &t };
            for (0..3) |_| {
                d.reset();
                try pg[1].draw(&x);
            }
            const before = counting.allocs + counting.resizes;
            const frames = 1000;
            const t0 = nowNs(io);
            for (0..frames) |_| {
                d.reset();
                try pg[1].draw(&x);
            }
            const t1 = nowNs(io);
            const after = counting.allocs + counting.resizes;
            std.debug.print("frame[{s}]  cmds={d}  {d:.1} µs/frame  heap calls after warm-up: {d} over {d} frames\n", .{ pg[0], d.cmds.items.len, us(t1 - t0) / frames, after - before, frames });
        }
    }
}

fn ms(ns: i96) f64 {
    return @as(f64, @floatFromInt(ns)) / 1e6;
}
fn us(ns: i96) f64 {
    return @as(f64, @floatFromInt(ns)) / 1e3;
}
