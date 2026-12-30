//! Native Select — simple, platform-styled select (no search/popover). Optgroups and
//! keyboard cycling; for rich features use `select`.
const std = @import("std");

pub const Option = struct { label: []const u8, value: []const u8 = "", group: []const u8 = "", disabled: bool = false };

pub const State = struct {
    selected: ?usize = null,
    pub fn selectedLabel(s: State, opts: []const Option, placeholder: []const u8) []const u8 {
        return if (s.selected) |i| opts[i].label else placeholder;
    }
    /// Up/Down cycle without opening (like platform <select> with focus).
    pub fn cycle(s: *State, opts: []const Option, dir: i2) void {
        if (opts.len == 0) return;
        var i: isize = if (s.selected) |x| @intCast(x) else -1;
        var guard: usize = 0;
        while (guard < opts.len) : (guard += 1) {
            i += dir;
            if (i < 0 or i >= @as(isize, @intCast(opts.len))) return;
            if (!opts[@intCast(i)].disabled) {
                s.selected = @intCast(i);
                return;
            }
        }
    }
    pub fn selectValue(s: *State, opts: []const Option, v: []const u8) bool {
        for (opts, 0..) |o, i| if (std.mem.eql(u8, o.value, v) and !o.disabled) {
            s.selected = i;
            return true;
        };
        return false;
    }
};

test "native select" {
    const opts = [_]Option{ .{ .label = "Lima", .value = "LIM" }, .{ .label = "Cusco", .value = "CUZ", .disabled = true }, .{ .label = "Piura", .value = "PIU" } };
    var s = State{};
    s.cycle(&opts, 1);
    s.cycle(&opts, 1);
    try std.testing.expectEqualStrings("Piura", s.selectedLabel(&opts, "Choose"));
    s.cycle(&opts, 1);
    try std.testing.expectEqual(@as(?usize, 2), s.selected);
    try std.testing.expect(!s.selectValue(&opts, "CUZ"));
}
