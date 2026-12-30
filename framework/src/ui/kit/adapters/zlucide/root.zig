//! ZLucide adapter: maps the kit's abstract `IconId` port onto `../zlucide` TinyVG bytes.
//! Only the icons named by `IconId` are referenced, so DCE keeps the rest of the
//! 2.5k-icon catalog out of the binary. The full catalog lives behind `browser.zig`.
const std = @import("std");
const lucide = @import("zlucide");
const icon = @import("../../core/icon.zig");

pub const paths = @import("paths.zig");
pub const tvg = lucide.tvg;
pub const canvas_size: f32 = @floatFromInt(lucide.canvas_size);
pub const stroke_width: f32 = lucide.stroke_width;

/// Comptime lookup: links exactly one icon.
pub fn bytesOf(comptime id: icon.IconId) []const u8 {
    return @field(lucide.icons, @tagName(id));
}

/// Runtime lookup restricted to the semantic set (inline switch => one blob per IconId).
pub fn bytes(id: icon.IconId) []const u8 {
    return switch (id) {
        inline else => |comptime_id| bytesOf(comptime_id),
    };
}

fn providerBytes(_: ?*const anyopaque, id: icon.IconId) ?[]const u8 {
    return bytes(id);
}

pub const provider: icon.Provider = .{ .bytesFn = providerBytes, .format = .tinyvg };

const tt = std.testing;

test "every semantic icon resolves to valid TinyVG on Lucide's 24px canvas" {
    for (std.enums.values(icon.IconId)) |id| {
        const b = provider.bytes(id).?;
        const inf = try lucide.tvg.info(b);
        try tt.expectEqual(@as(u32, lucide.canvas_size), inf.header.width);
        try tt.expect(inf.command_count > 0);
    }
}

test "IconId kebab names match ZLucide's upstream ids" {
    for (std.enums.values(icon.IconId)) |id| {
        const by_name = lucide.lookup.byName(id.name()) orelse return error.UnknownLucideName;
        try tt.expectEqualSlices(u8, bytes(id), by_name);
    }
}
