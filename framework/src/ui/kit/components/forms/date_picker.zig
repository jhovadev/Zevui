//! Date Picker — composition: trigger button / text input + Popover + Calendar. Parses typed
//! ISO dates, formats the trigger label, closes on selection (single) or range completion.
const std = @import("std");
const calendar = @import("../data_display/calendar.zig");
const date = @import("../../primitives/date.zig");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;

pub const State = struct {
    cal: calendar.State,
    open: bool = false,
    text: TextBuffer(24) = .{},
    invalid_text: bool = false,

    pub fn init(today: date.Date) State {
        return .{ .cal = calendar.State.init(today) };
    }
    pub fn toggle(s: *State) void {
        s.open = !s.open;
        if (s.open) if (s.cal.single) |d| {
            s.cal.month = d.startOfMonth();
            s.cal.focus = d;
        };
    }
    /// Day click inside the popover.
    pub fn pick(s: *State, o: calendar.Options, d: date.Date) void {
        if (!s.cal.select(o, d)) return;
        switch (o.mode) {
            .single => s.open = false,
            .range => if (s.cal.range.to != null) {
                s.open = false;
            },
            .multiple => {},
        }
        s.syncText(o);
    }
    fn syncText(s: *State, o: calendar.Options) void {
        var b: [24]u8 = undefined;
        s.text.setText(label(s.*, o, &b, ""));
        s.invalid_text = false;
    }
    /// Commit typed text (Enter/blur). Empty clears.
    pub fn commitText(s: *State, o: calendar.Options) void {
        const t = std.mem.trim(u8, s.text.text(), " ");
        if (t.len == 0) {
            s.cal.single = null;
            s.invalid_text = false;
            return;
        }
        const d = date.Date.parse(t) orelse {
            s.invalid_text = true;
            return;
        };
        if (calendar.State.isDisabled(o, d)) {
            s.invalid_text = true;
            return;
        }
        s.cal.single = d;
        s.cal.month = d.startOfMonth();
        s.cal.focus = d;
        s.invalid_text = false;
        s.syncText(o);
    }
    pub fn clear(s: *State) void {
        s.cal.single = null;
        s.cal.range = .{};
        s.cal.multiple_len = 0;
        s.text.clear();
    }
};

/// Trigger text: "2026-12-26", "2026-12-01 – 2026-12-15", "3 dates", or placeholder.
pub fn label(s: State, o: calendar.Options, buf: []u8, placeholder: []const u8) []const u8 {
    var a: [16]u8 = undefined;
    var b: [16]u8 = undefined;
    return switch (o.mode) {
        .single => if (s.cal.single) |d| std.fmt.bufPrint(buf, "{s}", .{d.format(&a)}) catch "" else placeholder,
        .range => if (s.cal.range.from) |f| (if (s.cal.range.to) |t| std.fmt.bufPrint(buf, "{s} - {s}", .{ f.format(&a), t.format(&b) }) catch "" else std.fmt.bufPrint(buf, "{s} - ...", .{f.format(&a)}) catch "") else placeholder,
        .multiple => if (s.cal.multiple_len > 0) std.fmt.bufPrint(buf, "{d} dates", .{s.cal.multiple_len}) catch "" else placeholder,
    };
}

test "picker flows" {
    const o = calendar.Options{};
    var s = State.init(.{ .year = 2026, .month = 12, .day = 26 });
    s.toggle();
    s.pick(o, .{ .year = 2026, .month = 12, .day = 31 });
    try std.testing.expect(!s.open);
    try std.testing.expectEqualStrings("2026-12-31", s.text.text());
    s.text.setText("2027-02-30");
    s.commitText(o);
    try std.testing.expect(s.invalid_text);
    s.text.setText("2027/2/3");
    s.commitText(o);
    try std.testing.expectEqualStrings("2027-02-03", s.text.text());
    const ro = calendar.Options{ .mode = .range };
    var r = State.init(.{ .year = 2026, .month = 12, .day = 1 });
    r.toggle();
    r.pick(ro, .{ .year = 2026, .month = 12, .day = 3 });
    try std.testing.expect(r.open);
    r.pick(ro, .{ .year = 2026, .month = 12, .day = 9 });
    try std.testing.expect(!r.open);
    var lb: [48]u8 = undefined;
    try std.testing.expectEqualStrings("2026-12-03 - 2026-12-09", label(r, ro, &lb, ""));
}
