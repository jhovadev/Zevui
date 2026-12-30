//! Model Selector — searchable model picker grouped by provider, with capability filters
//! (vision, tools, reasoning) and context-size labels. Built on Command.
const std = @import("std");
const command = @import("../navigation/command.zig");
const fmt = @import("../../primitives/format.zig");

pub const Caps = packed struct(u8) { vision: bool = false, tools: bool = false, reasoning: bool = false, _pad: u5 = 0 };
pub const Model = struct { id: []const u8, name: []const u8, provider: []const u8, context: u64 = 0, caps: Caps = .{}, local: bool = false };

pub fn Selector(comptime max: usize) type {
    return struct {
        const Self = @This();
        cmd: command.Command(max) = .{},
        selected: ?usize = null,
        require: Caps = .{},
        entries: [max]command.Entry = undefined,
        map: [max]u16 = undefined,
        n: usize = 0,

        /// Rebuild entries honoring capability filters; then fuzzy-filter by query.
        pub fn refresh(s: *Self, models: []const Model) void {
            s.n = 0;
            const need: u8 = @bitCast(s.require);
            for (models, 0..) |m, i| {
                if ((@as(u8, @bitCast(m.caps)) & need) != need or s.n == max) continue;
                s.entries[s.n] = .{ .label = m.name, .group = m.provider, .keywords = m.id };
                s.map[s.n] = @intCast(i);
                s.n += 1;
            }
            s.cmd.update(s.entries[0..s.n]);
        }
        pub fn accept(s: *Self) ?usize {
            const e = s.cmd.accept() orelse return null;
            s.selected = s.map[e];
            return s.selected;
        }
        pub fn modelAt(s: *const Self, hit: usize) u16 {
            return s.map[s.cmd.results()[hit].index];
        }
    };
}

pub fn contextLabel(m: Model, buf: []u8) []const u8 {
    if (m.context == 0) return "";
    return fmt.compact(m.context, buf);
}

test "filter by capability and search" {
    const models = [_]Model{
        .{ .id = "local-llama", .name = "Llama Local", .provider = "Local", .local = true, .context = 8192 },
        .{ .id = "vision-x", .name = "Vision X", .provider = "Acme", .caps = .{ .vision = true, .tools = true }, .context = 128_000 },
        .{ .id = "reason-y", .name = "Reasoner Y", .provider = "Acme", .caps = .{ .reasoning = true, .tools = true } },
    };
    var s = Selector(8){};
    s.require = .{ .tools = true };
    s.refresh(&models);
    try std.testing.expectEqual(@as(usize, 2), s.cmd.results().len);
    _ = s.cmd.query.insert("reas");
    s.refresh(&models);
    try std.testing.expectEqual(@as(?usize, 2), s.accept());
    var b: [16]u8 = undefined;
    try std.testing.expectEqualStrings("128.0K", contextLabel(models[1], &b));
}
