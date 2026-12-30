//! Data Table — headless table engine: multi-column stable sort, global + per-column filter,
//! row selection, column visibility and pagination over an index view (rows are never copied).
const std = @import("std");
const Allocator = std.mem.Allocator;
const Selection = @import("../../primitives/selection.zig").Selection;
const pagination = @import("../navigation/pagination.zig");
const table = @import("table.zig");

pub const SortDir = enum { asc, desc };
pub const SortKey = struct { column: u16, dir: SortDir };

pub fn DataTable(comptime Row: type) type {
    return struct {
        const Self = @This();
        pub const Column = struct {
            id: []const u8,
            header: []const u8,
            /// Text used for filtering/display (writes into scratch, returns slice).
            text: *const fn (row: *const Row, scratch: []u8) []const u8,
            /// Optional typed comparator; falls back to text comparison.
            compare: ?*const fn (a: *const Row, b: *const Row) std.math.Order = null,
            sortable: bool = true,
            hideable: bool = true,
            layout: table.Column = .{ .header = "" },
        };

        rows: []const Row,
        columns: []const Column,
        /// Filtered+sorted view of row indices.
        view: std.ArrayList(u32) = .empty,
        selection: Selection,
        sort: [3]SortKey = undefined,
        sort_len: usize = 0,
        global_filter: []const u8 = "",
        column_filters: [16][]const u8 = @splat(""),
        hidden: u64 = 0,
        page: pagination.State = .{ .page_size = 10 },

        pub fn init(gpa: Allocator, rows: []const Row, columns: []const Column) !Self {
            std.debug.assert(columns.len <= 16);
            var s = Self{ .rows = rows, .columns = columns, .selection = try Selection.init(gpa, .multiple, rows.len) };
            errdefer s.selection.deinit(gpa);
            try s.refresh(gpa);
            return s;
        }
        pub fn deinit(s: *Self, gpa: Allocator) void {
            s.view.deinit(gpa);
            s.selection.deinit(gpa);
        }

        /// Header click: cycles asc → desc → none. `additive` (Shift) keeps other keys.
        pub fn toggleSort(s: *Self, gpa: Allocator, col: u16, additive: bool) !void {
            if (!s.columns[col].sortable) return;
            var found: ?usize = null;
            for (s.sort[0..s.sort_len], 0..) |k, i| if (k.column == col) {
                found = i;
            };
            if (!additive) {
                const cur = if (found) |i| s.sort[i].dir else null;
                s.sort_len = 0;
                if (cur == null) s.pushSort(.{ .column = col, .dir = .asc }) else if (cur.? == .asc) s.pushSort(.{ .column = col, .dir = .desc });
            } else if (found) |i| {
                if (s.sort[i].dir == .asc) s.sort[i].dir = .desc else {
                    std.mem.copyForwards(SortKey, s.sort[i .. s.sort_len - 1], s.sort[i + 1 .. s.sort_len]);
                    s.sort_len -= 1;
                }
            } else s.pushSort(.{ .column = col, .dir = .asc });
            try s.refresh(gpa);
        }
        fn pushSort(s: *Self, k: SortKey) void {
            if (s.sort_len == s.sort.len) {
                std.mem.copyForwards(SortKey, s.sort[0 .. s.sort.len - 1], s.sort[1..]);
                s.sort_len -= 1;
            }
            s.sort[s.sort_len] = k;
            s.sort_len += 1;
        }
        pub fn sortDir(s: Self, col: u16) ?SortDir {
            for (s.sort[0..s.sort_len]) |k| if (k.column == col) return k.dir;
            return null;
        }
        pub fn setGlobalFilter(s: *Self, gpa: Allocator, q: []const u8) !void {
            s.global_filter = q;
            s.page.page = 0;
            try s.refresh(gpa);
        }
        pub fn setColumnFilter(s: *Self, gpa: Allocator, col: u16, q: []const u8) !void {
            s.column_filters[col] = q;
            s.page.page = 0;
            try s.refresh(gpa);
        }
        pub fn toggleColumn(s: *Self, col: u16) void {
            if (s.columns[col].hideable) s.hidden ^= @as(u64, 1) << @intCast(col);
        }
        pub fn isVisible(s: Self, col: u16) bool {
            return (s.hidden >> @intCast(col)) & 1 == 0;
        }

        fn containsIgnoreCase(h: []const u8, n: []const u8) bool {
            if (n.len == 0) return true;
            if (n.len > h.len) return false;
            var i: usize = 0;
            while (i + n.len <= h.len) : (i += 1) if (std.ascii.eqlIgnoreCase(h[i .. i + n.len], n)) return true;
            return false;
        }
        fn matches(s: *const Self, r: *const Row) bool {
            var scratch: [256]u8 = undefined;
            var any_global = s.global_filter.len == 0;
            for (s.columns, 0..) |c, ci| {
                const txt = c.text(r, &scratch);
                if (!containsIgnoreCase(txt, s.column_filters[ci])) return false;
                if (!any_global and containsIgnoreCase(txt, s.global_filter)) any_global = true;
            }
            return any_global;
        }
        fn less(s: *const Self, a: u32, b: u32) bool {
            var sa: [256]u8 = undefined;
            var sb: [256]u8 = undefined;
            for (s.sort[0..s.sort_len]) |k| {
                const c = s.columns[k.column];
                const ra = &s.rows[a];
                const rb = &s.rows[b];
                var o = if (c.compare) |f| f(ra, rb) else std.mem.order(u8, c.text(ra, &sa), c.text(rb, &sb));
                if (k.dir == .desc) o = o.invert();
                if (o != .eq) return o == .lt;
            }
            return a < b; // stable tiebreak on source order
        }
        /// Rebuilds the view. Allocates only when the view grows beyond its capacity.
        pub fn refresh(s: *Self, gpa: Allocator) !void {
            s.view.clearRetainingCapacity();
            try s.view.ensureTotalCapacity(gpa, s.rows.len);
            for (s.rows, 0..) |*r, i| if (s.matches(r)) s.view.appendAssumeCapacity(@intCast(i));
            // pdq + source-index tiebreak in `less` = deterministic, stable-equivalent order.
            if (s.sort_len > 0) std.mem.sortUnstable(u32, s.view.items, s, struct {
                fn lt(ctx: *Self, a: u32, b: u32) bool {
                    return ctx.less(a, b);
                }
            }.lt);
            s.page.total = s.view.items.len;
            s.page.clamp();
        }
        /// Row indices (into `rows`) for the current page.
        pub fn pageRows(s: Self) []const u32 {
            const r = s.page.range();
            return s.view.items[r[0]..r[1]];
        }
        /// Header checkbox selects/deselects all *filtered* rows.
        pub fn toggleAllFiltered(s: *Self) void {
            var all = true;
            for (s.view.items) |i| if (!s.selection.isSelected(i)) {
                all = false;
            };
            for (s.view.items) |i| s.selection.bits.setValue(i, !all);
        }
    };
}

const Person = struct { name: []const u8, age: u32, city: []const u8 };
fn pName(r: *const Person, _: []u8) []const u8 {
    return r.name;
}
fn pCity(r: *const Person, _: []u8) []const u8 {
    return r.city;
}
fn pAge(r: *const Person, b: []u8) []const u8 {
    return std.fmt.bufPrint(b, "{d}", .{r.age}) catch "";
}
fn cAge(a: *const Person, b: *const Person) std.math.Order {
    return std.math.order(a.age, b.age);
}

test "sort, multi-sort, filter, paginate, select — leak-checked" {
    const gpa = std.testing.allocator;
    const rows = [_]Person{
        .{ .name = "Ana", .age = 30, .city = "Lima" },
        .{ .name = "Luis", .age = 25, .city = "Cusco" },
        .{ .name = "Bea", .age = 30, .city = "Lima" },
        .{ .name = "Carlos", .age = 9, .city = "Piura" },
    };
    const T = DataTable(Person);
    const cols = [_]T.Column{
        .{ .id = "name", .header = "Name", .text = pName },
        .{ .id = "age", .header = "Age", .text = pAge, .compare = cAge },
        .{ .id = "city", .header = "City", .text = pCity },
    };
    var dt = try T.init(gpa, &rows, &cols);
    defer dt.deinit(gpa);
    try dt.toggleSort(gpa, 1, false); // age asc (typed: 9 < 25, not "9" > "25")
    try std.testing.expectEqualSlices(u32, &.{ 3, 1, 0, 2 }, dt.view.items);
    try dt.toggleSort(gpa, 1, false); // desc, stable among 30s
    try std.testing.expectEqualSlices(u32, &.{ 0, 2, 1, 3 }, dt.view.items);
    try dt.toggleSort(gpa, 0, true); // age desc, then name asc
    try std.testing.expectEqual(@as(usize, 2), dt.sort_len);
    try dt.setGlobalFilter(gpa, "lima");
    try std.testing.expectEqual(@as(usize, 2), dt.view.items.len);
    dt.toggleAllFiltered();
    try std.testing.expectEqual(@as(usize, 2), dt.selection.count());
    try dt.setGlobalFilter(gpa, "");
    dt.page.page_size = 3;
    dt.page.page = 1;
    try std.testing.expectEqual(@as(usize, 1), dt.pageRows().len);
    try dt.setColumnFilter(gpa, 2, "cus");
    try std.testing.expectEqualSlices(u32, &.{1}, dt.view.items);
}
