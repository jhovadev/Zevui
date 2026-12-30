//! Workbench model (no DVUI): composes the ZStack/ZLucide adapters behind the gallery's
//! interactive pages. Every engine is optional; with `-Denable_zstack=false` /
//! `-Denable_zlucide=false` the pages degrade to explanatory notices.
const std = @import("std");
const zevui = @import("zevui");
const kit = zevui.ui.kit;

pub const has_zstack = zevui.features.zstack;
pub const has_zlucide = zevui.features.zlucide;
const zs = zevui.adapters.zstack;
const browser = zevui.adapters.zlucide_browser;

pub const Page = enum { icons, form, table, charts, ai };
pub const page_titles = [_][]const u8{ "Primitives & Icons", "ZStack Form", "Virtual DataTable (10k)", "Native Charts", "Developer / AI Suite" };

pub const Row = struct { id: i64, name: []const u8, team: []const u8, status: []const u8, score: i64 };
pub const row_count = 10_000;
pub const row_h: f32 = 28;

pub const Command = struct { label: []const u8, kind: union(enum) { page: Page, theme, density, motion, accent } };
pub const commands = [_]Command{
    .{ .label = "Go to Primitives & Icons", .kind = .{ .page = .icons } },
    .{ .label = "Go to ZStack Form", .kind = .{ .page = .form } },
    .{ .label = "Go to Virtual DataTable", .kind = .{ .page = .table } },
    .{ .label = "Go to Native Charts", .kind = .{ .page = .charts } },
    .{ .label = "Go to Developer / AI Suite", .kind = .{ .page = .ai } },
    .{ .label = "Toggle dark / light theme", .kind = .theme },
    .{ .label = "Toggle density (compact / comfortable)", .kind = .density },
    .{ .label = "Toggle reduced motion", .kind = .motion },
    .{ .label = "Next accent color", .kind = .accent },
};

const Engines = if (has_zstack) struct {
    sys: zs.engines.store.ReactiveSystem,
    vs: zs.engines.foundation.VirtualScheduler,
    keys: zs.hotkeys.KeyboardEngine,
    form: zs.FormAdapter,
    rows: []Row,
    names: [][12]u8,
    table: zs.DataTable(Row),
    filter: zs.pacer.DebouncedSearch,
    chart: zs.ChartView,
    icons: zs.VirtualList,
    palette_id: u32 = 0,
    escape_id: u32 = 0,
} else void;

const Tables = if (has_zstack) zs.DataTable(Row) else void;
pub const columns = if (has_zstack) [_]Tables.Column{
    col("id", struct {
        fn a(r: *const Row) zs.engines.foundation.DynValue {
            return .int(r.id);
        }
    }.a),
    col("name", struct {
        fn a(r: *const Row) zs.engines.foundation.DynValue {
            return .str(r.name);
        }
    }.a),
    col("team", struct {
        fn a(r: *const Row) zs.engines.foundation.DynValue {
            return .str(r.team);
        }
    }.a),
    col("status", struct {
        fn a(r: *const Row) zs.engines.foundation.DynValue {
            return .str(r.status);
        }
    }.a),
    col("score", struct {
        fn a(r: *const Row) zs.engines.foundation.DynValue {
            return .int(r.score);
        }
    }.a),
} else [_]u8{};
fn col(comptime id: []const u8, comptime f: anytype) Tables.Column {
    return .{ .id = id, .accessor = f };
}
pub const column_titles = [_][]const u8{ "ID", "Name", "Team", "Status", "Score" };

pub const months = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug" };
pub const revenue = [_]f64{ 12, 19, 14, 22, 28, 31, 27, 35 };
pub const revenue_f32 = blk: {
    var out: [revenue.len]f32 = undefined;
    for (revenue, 0..) |v, i| out[i] = @floatCast(v);
    break :blk out;
};
pub const chart_w: f32 = 420;
pub const chart_h: f32 = 200;

pub const Workbench = struct {
    gpa: std.mem.Allocator = undefined,
    ready: bool = false,
    page: Page = .icons,
    appearance: kit.tokens.Appearance = .{ .theme = .mowa_obsidian },
    reduced_motion: bool = false,
    sidebar_collapsed: bool = false,
    palette_open: bool = false,
    palette_query: [64:0]u8 = @splat(0),
    palette_sel: usize = 0,
    nav_query: [64:0]u8 = @splat(0),
    icon_query: [64:0]u8 = @splat(0),
    icon_hits: [if (has_zlucide) 2600 else 1]u32 = undefined,
    icon_hit_count: usize = 0,
    icon_scroll: f32 = 0,
    copied: [96]u8 = undefined,
    copied_len: usize = 0,
    form_name: [64:0]u8 = @splat(0),
    form_email: [64:0]u8 = @splat(0),
    form_terms: bool = false,
    form_focus: ?usize = null,
    form_result: ?bool = null,
    filter_edit: [64:0]u8 = @splat(0),
    table_scroll: f32 = 0,
    /// Set when a palette command navigated to a workbench page (the gallery follows it).
    navigated: bool = false,
    hover: ?struct { x: f32, y: f32 } = null,
    z: if (has_zstack) ?*Engines else void = if (has_zstack) null else {},

    pub fn init(w: *Workbench, gpa: std.mem.Allocator) !void {
        w.gpa = gpa;
        if (has_zstack) w.z = try initEngines(w, gpa);
        w.searchIcons();
        w.ready = true;
    }
    pub fn deinit(w: *Workbench) void {
        if (!w.ready) return;
        if (has_zstack) if (w.z) |e| {
            e.filter.cancel();
            e.icons.deinit();
            e.chart.deinit();
            e.table.deinit();
            e.form.destroy();
            e.vs.deinit();
            e.sys.deinit();
            w.gpa.free(e.rows);
            w.gpa.free(e.names);
            w.gpa.destroy(e);
            w.z = null;
        };
        w.ready = false;
    }

    fn initEngines(w: *Workbench, gpa: std.mem.Allocator) !*Engines {
        const e = try gpa.create(Engines);
        errdefer gpa.destroy(e);
        e.sys = zs.engines.store.ReactiveSystem.init(gpa);
        errdefer e.sys.deinit();
        e.vs = zs.engines.foundation.VirtualScheduler.init(gpa);
        errdefer e.vs.deinit();
        try e.keys.init(.linux);
        e.palette_id = try e.keys.bind("Mod+K", .global, .{ .ctx = w, .f = onPalette });
        e.escape_id = try e.keys.bind("Escape", .modal, .{ .ctx = w, .f = onEscape });
        e.form = try zs.FormAdapter.create(gpa, &e.sys, e.vs.scheduler(), .obj(&.{}), &form_fields);
        errdefer e.form.destroy();
        e.rows = try gpa.alloc(Row, row_count);
        errdefer gpa.free(e.rows);
        e.names = try gpa.alloc([12]u8, row_count);
        errdefer gpa.free(e.names);
        const teams = [_][]const u8{ "core", "infra", "design", "data", "ai" };
        const status = [_][]const u8{ "active", "invited", "paused" };
        for (e.rows, 0..) |*r, i| {
            const n = std.fmt.bufPrint(&e.names[i], "user{d:0>5}", .{i}) catch unreachable;
            r.* = .{ .id = @intCast(i), .name = n, .team = teams[i % teams.len], .status = status[(i / 7) % status.len], .score = @intCast((i * 7919) % 1000) };
        }
        try e.table.init(gpa, e.rows, &columns, row_h);
        errdefer e.table.deinit();
        e.filter.init(e.vs.scheduler(), 150, .{ .ctx = w, .f = onFilter });
        const marks = [_]zs.charts.MarkSpec{
            .{ .id = "revenue", .kind = .bar, .x = .{ .category = &months }, .y = .{ .number = &revenue } },
            .{ .id = "trend", .kind = .line, .x = .{ .category = &months }, .y = .{ .number = &revenue }, .stroke_width = 2 },
        };
        e.chart = try zs.ChartView.init(gpa, .{ .width = chart_w, .height = chart_h, .marks = &marks });
        errdefer e.chart.deinit();
        e.icons = zs.VirtualList.init(gpa, 0, 40, 2);
        return e;
    }

    fn engines(w: *Workbench) *Engines {
        return w.z.?;
    }
    fn onPalette(ctx: ?*anyopaque, _: u32, _: zs.hotkeys.KeyEvent) void {
        const w: *Workbench = @ptrCast(@alignCast(ctx.?));
        w.openPalette();
    }
    fn onEscape(ctx: ?*anyopaque, _: u32, _: zs.hotkeys.KeyEvent) void {
        const w: *Workbench = @ptrCast(@alignCast(ctx.?));
        w.closePalette();
    }
    fn onFilter(ctx: *anyopaque, q: []const u8) void {
        const w: *Workbench = @ptrCast(@alignCast(ctx));
        w.engines().table.setGlobalFilter(q);
        w.table_scroll = 0;
    }

    // ---- frame / keyboard ------------------------------------------------------------
    /// Host calls this once per frame with the elapsed time; timers run on virtual time.
    pub fn tick(w: *Workbench, dt_ms: i64) void {
        if (has_zstack) if (w.z) |e| e.vs.advanceMs(dt_ms);
    }
    pub fn key(w: *Workbench, k: KeyInput) void {
        if (has_zstack) {
            if (w.z) |e| _ = e.keys.handle(k.event());
        } else if (k.ctrl and std.ascii.eqlIgnoreCase(k.key, "k")) w.openPalette() else if (std.mem.eql(u8, k.key, "Escape")) w.closePalette();
    }
    pub const KeyInput = if (has_zstack) zs.hotkeys.KeyInput else struct { key: []const u8, ctrl: bool = false };

    pub fn shortcutLabel(buf: []u8) []const u8 {
        if (has_zstack) return zs.hotkeys.label("Mod+K", .linux, buf) catch "Ctrl+K";
        return "Ctrl+K";
    }

    // ---- command palette -------------------------------------------------------------
    pub fn openPalette(w: *Workbench) void {
        if (w.palette_open) return;
        w.palette_open = true;
        w.palette_sel = 0;
        @memset(&w.palette_query, 0);
        if (has_zstack) if (w.z) |e| e.keys.push(.modal) catch {};
    }
    pub fn closePalette(w: *Workbench) void {
        if (!w.palette_open) return;
        w.palette_open = false;
        if (has_zstack) if (w.z) |e| {
            _ = e.keys.pop();
        };
    }
    /// Fuzzy-ranked command indices for the current query.
    pub fn paletteMatches(w: *const Workbench, out: []kit.primitives.fuzzy.Hit) []kit.primitives.fuzzy.Hit {
        var labels: [commands.len][]const u8 = undefined;
        for (commands, 0..) |c, i| labels[i] = c.label;
        return kit.primitives.fuzzy.filter(std.mem.sliceTo(&w.palette_query, 0), &labels, out);
    }
    pub fn runCommand(w: *Workbench, i: usize) void {
        switch (commands[i].kind) {
            .page => |p| {
                w.page = p;
                w.navigated = true;
            },
            .theme => w.appearance.theme = if (w.appearance.theme.isLight()) .mowa_obsidian else .light,
            .density => w.appearance.density = if (w.appearance.density == .compact) .comfortable else .compact,
            .motion => w.reduced_motion = !w.reduced_motion,
            .accent => {
                const tags = std.enums.values(kit.tokens.Accent);
                w.appearance.accent = tags[(@backingInt(w.appearance.accent) + 1) % tags.len];
            },
        }
        w.closePalette();
    }
    pub fn tokens(w: *const Workbench, provider: kit.icon.Provider) kit.Tokens {
        return kit.tokens.resolveWith(w.appearance, .{ .reduced_motion = w.reduced_motion, .icons = provider });
    }

    // ---- icon browser ---------------------------------------------------------------
    pub fn searchIcons(w: *Workbench) void {
        if (!has_zlucide) return;
        w.icon_hit_count = browser.search(std.mem.sliceTo(&w.icon_query, 0), false, &w.icon_hits).len;
        w.icon_scroll = 0;
        if (has_zstack) if (w.z) |e| e.icons.setCount(browser.rowCount(w.icon_hit_count, icon_cols)) catch {};
    }
    pub const icon_cols = 8;
    pub fn copyIcon(w: *Workbench, index: u32) []const u8 {
        if (!has_zlucide) return "";
        const s = browser.copyText(index, &w.copied);
        w.copied_len = s.len;
        return s;
    }
    pub fn copiedText(w: *const Workbench) []const u8 {
        return w.copied[0..w.copied_len];
    }

    // ---- form ------------------------------------------------------------------------
    pub const form_fields = if (has_zstack) [_]zs.form.FieldSpec{
        .{ .name = "name", .label = "Full name", .on_change = zs.form.validators.required, .on_submit = zs.form.validators.required },
        .{ .name = "email", .label = "Email", .on_blur = zs.form.validators.email, .on_submit = zs.form.validators.required },
        .{ .name = "terms", .label = "Accept the terms", .widget = .checkbox, .on_submit = zs.form.validators.required },
    } else [_]u8{};
    pub fn formSubmit(w: *Workbench) !void {
        const r = try w.engines().form.submit();
        w.form_result = r.ok;
        w.form_focus = r.first_invalid;
    }

    // ---- table -----------------------------------------------------------------------
    pub fn filterInput(w: *Workbench) !void {
        try w.engines().filter.input(std.mem.sliceTo(&w.filter_edit, 0));
    }
};

test "workbench boots, palette commands run, and minimal builds degrade cleanly" {
    var w: Workbench = .{};
    try w.init(std.testing.allocator);
    defer w.deinit();
    var hits: [commands.len]kit.primitives.fuzzy.Hit = undefined;
    w.openPalette();
    @memcpy(w.palette_query[0..5], "dense");
    const m = w.paletteMatches(&hits);
    try std.testing.expect(m.len >= 1);
    try std.testing.expectEqual(@as(u32, 6), m[0].index);
    w.runCommand(m[0].index);
    try std.testing.expect(!w.palette_open);
    try std.testing.expectEqual(kit.tokens.Density.comfortable, w.appearance.density);
    w.key(if (has_zstack) .{ .key = "k", .code = "KeyK", .ctrl = true } else .{ .key = "k", .ctrl = true });
    try std.testing.expect(w.palette_open);
    w.key(if (has_zstack) .{ .key = "Escape", .code = "Escape" } else .{ .key = "Escape" });
    try std.testing.expect(!w.palette_open);
    w.runCommand(7);
    try std.testing.expect(w.tokens(kit.icon.Provider.none).motion.reduced_motion);
}

test "icon browser search + copy (ZLucide) and 10k table debounced filter (ZStack)" {
    var w: Workbench = .{};
    try w.init(std.testing.allocator);
    defer w.deinit();
    if (has_zlucide) {
        try std.testing.expect(w.icon_hit_count > 2000);
        @memcpy(w.icon_query[0..7], "chevron");
        w.searchIcons();
        try std.testing.expect(w.icon_hit_count >= 4 and w.icon_hit_count < 100);
        try std.testing.expect(std.mem.startsWith(u8, w.copyIcon(w.icon_hits[0]), "lucide.icons."));
        try std.testing.expectEqualStrings(w.copiedText(), w.copied[0..w.copied_len]);
    }
    if (has_zstack) {
        const e = w.z.?;
        try std.testing.expectEqual(@as(usize, row_count), try e.table.rowCount());
        @memcpy(w.filter_edit[0..8], "user0999");
        try w.filterInput();
        try std.testing.expectEqual(@as(usize, row_count), try e.table.rowCount());
        w.tick(100);
        try std.testing.expectEqual(@as(usize, row_count), try e.table.rowCount());
        w.tick(60);
        try std.testing.expectEqual(@as(usize, 10), try e.table.rowCount());
        try e.form.setText("name", "Ada");
        try w.formSubmit();
        try std.testing.expectEqual(@as(?bool, false), w.form_result);
        try std.testing.expectEqual(@as(?usize, 1), w.form_focus);
        const p = e.chart.scene.points[2];
        try std.testing.expectEqual(@as(usize, 2), e.chart.hover(@floatCast(p.x_pixel), @floatCast(p.y_pixel), 8).?.datum_index);
    }
}
