//! Proleptic Gregorian civil dates (Calendar, Date Picker). Pure and allocation-free.
const std = @import("std");

pub const Weekday = enum(u3) { sunday, monday, tuesday, wednesday, thursday, friday, saturday };

pub const Date = struct {
    year: i32,
    month: u8, // 1..12
    day: u8, // 1..31

    pub fn isLeap(y: i32) bool {
        return (@mod(y, 4) == 0 and @mod(y, 100) != 0) or @mod(y, 400) == 0;
    }
    pub fn daysInMonth(y: i32, m: u8) u8 {
        return switch (m) {
            1, 3, 5, 7, 8, 10, 12 => 31,
            4, 6, 9, 11 => 30,
            2 => if (isLeap(y)) 29 else 28,
            else => 0,
        };
    }
    pub fn valid(d: Date) bool {
        return d.month >= 1 and d.month <= 12 and d.day >= 1 and d.day <= daysInMonth(d.year, d.month);
    }
    /// Days since 1970-01-01 (Howard Hinnant's algorithm).
    pub fn toDays(d: Date) i64 {
        const y: i64 = @as(i64, d.year) - @intFromBool(d.month <= 2);
        const era = @divFloor(y, 400);
        const yoe = y - era * 400;
        const m: i64 = d.month;
        const doy = @divFloor(153 * (if (m > 2) m - 3 else m + 9) + 2, 5) + d.day - 1;
        const doe = yoe * 365 + @divFloor(yoe, 4) - @divFloor(yoe, 100) + doy;
        return era * 146097 + doe - 719468;
    }
    pub fn fromDays(z0: i64) Date {
        const z = z0 + 719468;
        const era = @divFloor(z, 146097);
        const doe = z - era * 146097;
        const yoe = @divFloor(doe - @divFloor(doe, 1460) + @divFloor(doe, 36524) - @divFloor(doe, 146096), 365);
        const doy = doe - (365 * yoe + @divFloor(yoe, 4) - @divFloor(yoe, 100));
        const mp = @divFloor(5 * doy + 2, 153);
        const d = doy - @divFloor(153 * mp + 2, 5) + 1;
        const m = if (mp < 10) mp + 3 else mp - 9;
        return .{ .year = @intCast(yoe + era * 400 + @intFromBool(m <= 2)), .month = @intCast(m), .day = @intCast(d) };
    }
    pub fn weekday(d: Date) Weekday {
        return @fromBackingInt(@intCast(@as(u3, @intCast(@mod(d.toDays() + 4, 7))))); // 1970-01-01 was Thursday
    }
    pub fn addDays(d: Date, n: i64) Date {
        return fromDays(d.toDays() + n);
    }
    /// Clamps the day (Jan 31 + 1 month = Feb 28/29).
    pub fn addMonths(d: Date, n: i32) Date {
        const total = @as(i64, d.year) * 12 + (d.month - 1) + n;
        const y: i32 = @intCast(@divFloor(total, 12));
        const m: u8 = @intCast(@mod(total, 12) + 1);
        return .{ .year = y, .month = m, .day = @min(d.day, daysInMonth(y, m)) };
    }
    pub fn order(a: Date, b: Date) std.math.Order {
        return std.math.order(a.toDays(), b.toDays());
    }
    pub fn eql(a: Date, b: Date) bool {
        return a.year == b.year and a.month == b.month and a.day == b.day;
    }
    pub fn startOfMonth(d: Date) Date {
        return .{ .year = d.year, .month = d.month, .day = 1 };
    }
    /// ISO-8601 `YYYY-MM-DD`.
    pub fn format(d: Date, buf: []u8) []const u8 {
        return std.fmt.bufPrint(buf, "{d:0>4}-{d:0>2}-{d:0>2}", .{ @as(u32, @intCast(@max(d.year, 0))), d.month, d.day }) catch "";
    }
    pub fn parse(s: []const u8) ?Date {
        const t = std.mem.trim(u8, s, " ");
        var it = std.mem.splitAny(u8, t, "-/.");
        const y = std.fmt.parseInt(i32, it.next() orelse return null, 10) catch return null;
        const m = std.fmt.parseInt(u8, it.next() orelse return null, 10) catch return null;
        const d = std.fmt.parseInt(u8, it.next() orelse return null, 10) catch return null;
        if (it.next() != null) return null;
        const r = Date{ .year = y, .month = m, .day = d };
        return if (r.valid()) r else null;
    }
};

/// 6×7 month grid starting on `week_start`. Cells outside the month are flagged.
pub const MonthGrid = struct {
    cells: [42]Date,
    first_in_month: u8,
    days: u8,

    pub fn build(month: Date, week_start: Weekday) MonthGrid {
        const first = month.startOfMonth();
        const offset: i64 = @mod(@as(i64, @backingInt(first.weekday())) - @backingInt(week_start), 7);
        var g = MonthGrid{ .cells = undefined, .first_in_month = @intCast(offset), .days = Date.daysInMonth(first.year, first.month) };
        const base = first.toDays() - offset;
        for (&g.cells, 0..) |*c, i| c.* = Date.fromDays(base + @as(i64, @intCast(i)));
        return g;
    }
    pub fn inMonth(g: MonthGrid, i: usize) bool {
        return i >= g.first_in_month and i < @as(usize, g.first_in_month) + g.days;
    }
};

test "civil date round-trip across 800 years" {
    var z: i64 = -146097;
    while (z < 146097) : (z += 37) {
        const d = Date.fromDays(z);
        try std.testing.expect(d.valid());
        try std.testing.expectEqual(z, d.toDays());
    }
}

test "leap years, weekday, month arithmetic, parse" {
    try std.testing.expect(Date.isLeap(2000) and !Date.isLeap(1900) and Date.isLeap(2028));
    try std.testing.expectEqual(Weekday.saturday, (Date{ .year = 2026, .month = 12, .day = 26 }).weekday());
    const j31 = Date{ .year = 2028, .month = 1, .day = 31 };
    try std.testing.expect(j31.addMonths(1).eql(.{ .year = 2028, .month = 2, .day = 29 }));
    try std.testing.expect(j31.addMonths(-13).eql(.{ .year = 2026, .month = 12, .day = 31 }));
    try std.testing.expect(Date.parse("2026-02-29") == null);
    var buf: [16]u8 = undefined;
    try std.testing.expectEqualStrings("2026-03-07", Date.parse("2026/3/7").?.format(&buf));
}

test "month grid" {
    const g = MonthGrid.build(.{ .year = 2026, .month = 12, .day = 1 }, .monday);
    // Dec 1 2026 is a Tuesday → offset 1 with Monday start
    try std.testing.expectEqual(@as(u8, 1), g.first_in_month);
    try std.testing.expect(g.cells[1].eql(.{ .year = 2026, .month = 12, .day = 1 }));
    try std.testing.expect(!g.inMonth(0) and g.inMonth(31) and !g.inMonth(32));
}
