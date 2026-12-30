//! Index-based selection with anchor (shift-range) semantics. Allocation is explicit.
const std = @import("std");
const Allocator = std.mem.Allocator;
const Bits = std.DynamicBitSetUnmanaged;

pub const Mode = enum { none, single, multiple };

pub const Selection = struct {
    mode: Mode = .single,
    bits: Bits = .{},
    anchor: ?usize = null,

    pub fn init(gpa: Allocator, mode: Mode, n: usize) Allocator.Error!Selection {
        return .{ .mode = mode, .bits = try Bits.initEmpty(gpa, n) };
    }
    pub fn deinit(s: *Selection, gpa: Allocator) void {
        s.bits.deinit(gpa);
        s.* = undefined;
    }
    pub fn resize(s: *Selection, gpa: Allocator, n: usize) Allocator.Error!void {
        try s.bits.resize(gpa, n, false);
        if (s.anchor) |a| if (a >= n) {
            s.anchor = null;
        };
    }
    pub fn len(s: Selection) usize {
        return s.bits.bit_length;
    }
    pub fn isSelected(s: Selection, i: usize) bool {
        return i < s.bits.bit_length and s.bits.isSet(i);
    }
    pub fn count(s: Selection) usize {
        return s.bits.count();
    }
    pub fn clear(s: *Selection) void {
        s.bits.unsetAll();
        s.anchor = null;
    }
    /// Plain click: replace selection (single & multiple).
    pub fn select(s: *Selection, i: usize) void {
        if (s.mode == .none or i >= s.len()) return;
        s.bits.unsetAll();
        s.bits.set(i);
        s.anchor = i;
    }
    /// Ctrl/Cmd-click (multiple) or checkbox.
    pub fn toggle(s: *Selection, i: usize) void {
        if (i >= s.len()) return;
        switch (s.mode) {
            .none => {},
            .single => if (s.bits.isSet(i)) s.clear() else s.select(i),
            .multiple => {
                s.bits.toggle(i);
                s.anchor = i;
            },
        }
    }
    /// Shift-click: select inclusive range from anchor.
    pub fn extendTo(s: *Selection, i: usize) void {
        if (s.mode != .multiple or i >= s.len()) return s.select(i);
        const a = s.anchor orelse return s.select(i);
        s.bits.unsetAll();
        s.bits.setRangeValue(.{ .start = @min(a, i), .end = @max(a, i) + 1 }, true);
    }
    pub fn selectAll(s: *Selection) void {
        if (s.mode == .multiple) s.bits.setAll();
    }
    pub const AllState = enum { none, some, all };
    /// Header checkbox tri-state for Data Table.
    pub fn allState(s: Selection) AllState {
        const c = s.count();
        return if (c == 0) .none else if (c == s.len()) .all else .some;
    }
    pub fn first(s: *const Selection) ?usize {
        var it = s.bits.iterator(.{});
        return it.next();
    }
};

test "single/multiple/range selection without leaks" {
    const gpa = std.testing.allocator;
    var s = try Selection.init(gpa, .multiple, 10);
    defer s.deinit(gpa);
    s.select(2);
    s.extendTo(5);
    try std.testing.expectEqual(@as(usize, 4), s.count());
    s.toggle(3);
    try std.testing.expect(!s.isSelected(3));
    try std.testing.expectEqual(Selection.AllState.some, s.allState());
    s.selectAll();
    try std.testing.expectEqual(Selection.AllState.all, s.allState());
    try s.resize(gpa, 3);
    try std.testing.expectEqual(@as(usize, 3), s.count());

    var one = try Selection.init(gpa, .single, 4);
    defer one.deinit(gpa);
    one.extendTo(1);
    one.toggle(3);
    try std.testing.expectEqual(@as(usize, 1), one.count());
    try std.testing.expectEqual(@as(?usize, 3), one.first());
}
