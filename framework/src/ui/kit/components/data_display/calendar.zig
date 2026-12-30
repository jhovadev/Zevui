//! Calendar — month grid with single/range/multiple selection, min/max, disabled days,
//! keyboard navigation (arrows, PageUp/Down, Home/End) and multi-month display.
const std = @import("std");
const date = @import("../../primitives/date.zig");
const Date = date.Date;

pub const Mode = enum { single, range, multiple };
pub const Range = struct { from: ?Date = null, to: ?Date = null };

pub const Options = struct {
    mode: Mode = .single,
    week_start: date.Weekday = .monday,
    min: ?Date = null,
    max: ?Date = null,
    disabled_weekdays: u7 = 0, // bit per weekday (0 = Sunday)
    months: u8 = 1,
    today: ?Date = null,
};

pub const DayState = struct {
    selected: bool = false,
    range_start: bool = false,
    range_end: bool = false,
    in_range: bool = false,
    today: bool = false,
    outside: bool = false,
    disabled: bool = false,
    focused: bool = false,
};

pub const max_multiple = 31;

pub const State = struct {
    month: Date, // any day in displayed (first) month
    focus: Date,
    single: ?Date = null,
    range: Range = .{},
    multiple: [max_multiple]Date = undefined,
    multiple_len: usize = 0,

    pub fn init(month: Date) State {
        return .{ .month = month.startOfMonth(), .focus = month };
    }

    pub fn isDisabled(o: Options, d: Date) bool {
        if (o.min) |m| if (d.order(m) == .lt) return true;
        if (o.max) |m| if (d.order(m) == .gt) return true;
        return (o.disabled_weekdays >> @backingInt(d.weekday())) & 1 == 1;
    }

    pub fn select(s: *State, o: Options, d: Date) bool {
        if (isDisabled(o, d)) return false;
        s.focus = d;
        switch (o.mode) {
            .single => s.single = if (s.single != null and s.single.?.eql(d)) null else d,
            .range => {
                if (s.range.from == null or s.range.to != null) {
                    s.range = .{ .from = d };
                } else if (d.order(s.range.from.?) == .lt) {
                    const prev = s.range.from; // copy first: result-location aliasing
                    s.range = .{ .from = d, .to = prev };
                } else s.range.to = d;
            },
            .multiple => {
                for (s.multiple[0..s.multiple_len], 0..) |m, i| if (m.eql(d)) {
                    s.multiple[i] = s.multiple[s.multiple_len - 1];
                    s.multiple_len -= 1;
                    return true;
                };
                if (s.multiple_len == max_multiple) return false;
                s.multiple[s.multiple_len] = d;
                s.multiple_len += 1;
            },
        }
        return true;
    }

    pub fn dayState(s: State, o: Options, d: Date, displayed_month: Date) DayState {
        var r = DayState{
            .outside = d.month != displayed_month.month or d.year != displayed_month.year,
            .disabled = isDisabled(o, d),
            .focused = d.eql(s.focus),
            .today = if (o.today) |t| d.eql(t) else false,
        };
        switch (o.mode) {
            .single => r.selected = s.single != null and s.single.?.eql(d),
            .multiple => for (s.multiple[0..s.multiple_len]) |m| if (m.eql(d)) {
                r.selected = true;
            },
            .range => if (s.range.from) |f| {
                r.range_start = d.eql(f);
                if (s.range.to) |t| {
                    r.range_end = d.eql(t);
                    r.in_range = d.order(f) != .lt and d.order(t) != .gt;
                }
                r.selected = r.range_start or r.range_end;
            },
        }
        return r;
    }

    pub const Key = enum { left, right, up, down, page_up, page_down, home, end, shift_page_up, shift_page_down };
    pub fn key(s: *State, o: Options, k: Key) void {
        var f = switch (k) {
            .left => s.focus.addDays(-1),
            .right => s.focus.addDays(1),
            .up => s.focus.addDays(-7),
            .down => s.focus.addDays(7),
            .page_up => s.focus.addMonths(-1),
            .page_down => s.focus.addMonths(1),
            .shift_page_up => s.focus.addMonths(-12),
            .shift_page_down => s.focus.addMonths(12),
            .home => s.focus.addDays(-@as(i64, @mod(@as(i64, @backingInt(s.focus.weekday())) - @backingInt(o.week_start), 7))),
            .end => s.focus.addDays(6 - @as(i64, @mod(@as(i64, @backingInt(s.focus.weekday())) - @backingInt(o.week_start), 7))),
        };
        if (o.min) |m| if (f.order(m) == .lt) {
            f = m;
        };
        if (o.max) |m| if (f.order(m) == .gt) {
            f = m;
        };
        s.focus = f;
        // keep focus visible across the displayed months
        const first = s.month;
        const last = first.addMonths(@as(i32, o.months) - 1);
        if (f.order(first) == .lt) s.month = f.startOfMonth();
        if (f.startOfMonth().order(last) == .gt) s.month = f.startOfMonth().addMonths(-(@as(i32, o.months) - 1));
    }
    pub fn nextMonth(s: *State) void {
        s.month = s.month.addMonths(1);
    }
    pub fn prevMonth(s: *State) void {
        s.month = s.month.addMonths(-1);
    }
    pub fn grid(s: State, o: Options, offset: u8) date.MonthGrid {
        return date.MonthGrid.build(s.month.addMonths(offset), o.week_start);
    }
};

test "range selection normalizes order and states" {
    const o = Options{ .mode = .range };
    var s = State.init(.{ .year = 2026, .month = 12, .day = 1 });
    _ = s.select(o, .{ .year = 2026, .month = 12, .day = 20 });
    _ = s.select(o, .{ .year = 2026, .month = 12, .day = 10 });
    try std.testing.expectEqual(@as(u8, 10), s.range.from.?.day);
    const st = s.dayState(o, .{ .year = 2026, .month = 12, .day = 15 }, s.month);
    try std.testing.expect(st.in_range and !st.selected);
}

test "min/max and disabled weekends; keyboard crosses months" {
    const o = Options{ .min = .{ .year = 2026, .month = 12, .day = 5 }, .disabled_weekdays = 0b1000001 };
    var s = State.init(.{ .year = 2026, .month = 12, .day = 31 });
    try std.testing.expect(!s.select(o, .{ .year = 2026, .month = 12, .day = 4 }));
    try std.testing.expect(!s.select(o, .{ .year = 2026, .month = 12, .day = 26 })); // Saturday
    try std.testing.expect(s.select(o, .{ .year = 2026, .month = 12, .day = 31 }));
    s.key(o, .right);
    try std.testing.expectEqual(@as(u8, 1), s.month.month);
    try std.testing.expectEqual(@as(i32, 2027), s.month.year);
    s.key(o, .home); // Jan 1 2027 = Friday → Monday Dec 28
    try std.testing.expectEqual(@as(u8, 28), s.focus.day);
    s.key(o, .shift_page_up);
    try std.testing.expect(s.focus.eql(o.min.?));
}

test "multiple toggle" {
    const o = Options{ .mode = .multiple };
    var s = State.init(.{ .year = 2026, .month = 1, .day = 1 });
    _ = s.select(o, .{ .year = 2026, .month = 1, .day = 2 });
    _ = s.select(o, .{ .year = 2026, .month = 1, .day = 3 });
    _ = s.select(o, .{ .year = 2026, .month = 1, .day = 2 });
    try std.testing.expectEqual(@as(usize, 1), s.multiple_len);
}
