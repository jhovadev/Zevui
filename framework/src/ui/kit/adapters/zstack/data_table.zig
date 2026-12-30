//! data-table engine: zstack-table (sorting, filtering, visibility/sizing, selection,
//! pagination) + zstack-table-virtual (Fenwick virtual scrolling at steady frame cost).
const std = @import("std");
const f = @import("zstack_foundation");
const tb = @import("zstack_table");
const tv = @import("zstack_table_virtual");

pub const features: tb.FeatureConfig = .{
    .row_sorting = true,
    .column_filtering = true,
    .global_filtering = true,
    .row_selection = true,
    .column_visibility = true,
    .column_sizing = true,
    .row_pagination = false,
};

pub const SortDir = enum { none, asc, desc };

pub fn DataTable(comptime Row: type) type {
    return struct {
        const Self = @This();
        pub const Engine = tb.Table(Row, features);
        pub const Column = tb.ColumnDef(Row);
        pub const Virt = tv.TableVirtualizer(Engine);

        gpa: std.mem.Allocator,
        table: Engine,
        virt: Virt,
        rows: std.ArrayList(tv.VisibleRow) = .empty,
        /// Last frame's visible-row count, for the gallery's readout.
        last_visible: usize = 0,

        /// In-place: the virtualizer keeps a pointer to `table`.
        pub fn init(self: *Self, gpa: std.mem.Allocator, data: []const Row, columns: []const Column, row_h: f32) !void {
            self.gpa = gpa;
            self.rows = .empty;
            self.last_visible = 0;
            self.table = try Engine.init(gpa, data, columns);
            errdefer self.table.deinit();
            self.virt = try Virt.init(gpa, &self.table, .{ .count = 0, .estimate_size = row_h, .overscan = 4 });
        }
        pub fn deinit(self: *Self) void {
            self.rows.deinit(self.gpa);
            self.virt.deinit();
            self.table.deinit();
        }

        pub fn sortDir(self: *const Self, id: []const u8) SortDir {
            for (self.table.sorting.items) |s| if (std.mem.eql(u8, s.id, id)) return if (s.desc) .desc else .asc;
            return .none;
        }
        /// Header click: none -> asc -> desc -> none (shift = multi-sort).
        pub fn toggleSort(self: *Self, id: []const u8, multi: bool) !void {
            try self.table.toggleSorting(id, multi);
        }
        /// Usually called from a `pacer.DebouncedSearch` commit, never per keystroke.
        pub fn setGlobalFilter(self: *Self, q: []const u8) void {
            self.table.setGlobalFilter(if (q.len == 0) null else q);
        }
        pub fn setColumnFilter(self: *Self, id: []const u8, v: ?f.DynValue) !void {
            try self.table.setColumnFilter(id, v);
        }
        pub fn setColumnVisible(self: *Self, id: []const u8, on: bool) void {
            self.table.setColumnVisible(id, on);
        }
        pub fn toggleSelected(self: *Self, row: tb.RowHandle) !void {
            try self.table.toggleRowSelected(row, null);
        }
        pub fn isSelected(self: *const Self, row: tb.RowHandle) bool {
            return self.table.getIsSelected(row);
        }
        pub fn selectedCount(self: *const Self) usize {
            return self.table.selectedCount();
        }
        pub fn rowCount(self: *Self) !usize {
            return (try self.table.getRowModel()).len;
        }
        pub fn setViewport(self: *Self, h: f32, scroll_y: f32) void {
            self.virt.virt.setViewport(h);
            self.virt.virt.setScrollOffset(self.virt.virt.clampOffset(scroll_y));
        }
        pub fn totalHeight(self: *const Self) f32 {
            return @floatCast(self.virt.virt.getTotalSize());
        }
        /// Rows to paint this frame; slice valid until the next call.
        pub fn visibleRows(self: *Self) ![]const tv.VisibleRow {
            try self.virt.getVisibleRows(&self.rows);
            self.last_visible = self.rows.items.len;
            return self.rows.items;
        }
        pub fn cell(self: *const Self, row: tb.RowHandle, col: usize) f.DynValue {
            return self.table.cellValue(row, col);
        }
    };
}

const tt = std.testing;

const Person = struct { id: i64, name: []const u8, team: []const u8, score: i64 };
const cols = [_]DataTable(Person).Column{
    .{ .id = "id", .accessor = struct {
        fn a(p: *const Person) f.DynValue {
            return .int(p.id);
        }
    }.a },
    .{ .id = "name", .accessor = struct {
        fn a(p: *const Person) f.DynValue {
            return .str(p.name);
        }
    }.a },
    .{ .id = "team", .accessor = struct {
        fn a(p: *const Person) f.DynValue {
            return .str(p.team);
        }
    }.a },
    .{ .id = "score", .accessor = struct {
        fn a(p: *const Person) f.DynValue {
            return .int(p.score);
        }
    }.a },
};

test "10k-row virtual table: sort, filter, select and steady memory while scrolling" {
    const harness = @import("zstack_harness");
    var ca = harness.CountingAllocator.init(tt.allocator);
    const gpa = ca.allocator();
    const data = try tt.allocator.alloc(Person, 10_000);
    defer tt.allocator.free(data);
    const teams = [_][]const u8{ "core", "infra", "design", "data" };
    var names: [10_000][12]u8 = undefined;
    for (data, 0..) |*p, i| {
        const n = std.fmt.bufPrint(&names[i], "user{d:0>5}", .{i}) catch unreachable;
        p.* = .{ .id = @intCast(i), .name = n, .team = teams[i % 4], .score = @intCast((i * 7919) % 1000) };
    }
    var dt: DataTable(Person) = undefined;
    try dt.init(gpa, data, &cols, 28);
    defer dt.deinit();

    dt.setViewport(560, 0);
    try tt.expectEqual(@as(usize, 10_000), try dt.rowCount());
    var rows = try dt.visibleRows();
    try tt.expect(rows.len <= 20 + 8 + 1);

    try dt.toggleSort("score", false);
    try tt.expectEqual(SortDir.asc, dt.sortDir("score"));
    rows = try dt.visibleRows();
    try tt.expect(dt.cell(rows[0].row, 3).int_val <= dt.cell(rows[1].row, 3).int_val);

    dt.setGlobalFilter("user0999");
    try tt.expectEqual(@as(usize, 10), try dt.rowCount());
    dt.setGlobalFilter("");
    try tt.expectEqual(@as(usize, 10_000), try dt.rowCount());

    rows = try dt.visibleRows();
    try dt.toggleSelected(rows[0].row);
    try tt.expect(dt.isSelected(rows[0].row));
    try tt.expectEqual(@as(usize, 1), dt.selectedCount());

    dt.setViewport(560, 28 * 5000);
    _ = try dt.visibleRows();
    const warm = ca.live_bytes;
    var y: f32 = 0;
    while (y < 28 * 9_900) : (y += 28 * 331) {
        dt.setViewport(560, y);
        rows = try dt.visibleRows();
        try tt.expect(rows.len <= 20 + 8 + 2);
    }
    try tt.expectEqual(warm, ca.live_bytes);
}
