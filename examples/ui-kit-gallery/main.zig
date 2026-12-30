//! Native DVUI/SDL3 gallery for the Zevui UI kit (no web runtime). Run: zig build ui-kit-gallery
const std = @import("std");
const dvui = @import("dvui");
const config = @import("zevui_config");
const gallery = @import("gallery.zig");

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .title = std.fmt.comptimePrint("{s}", .{config.title}),
        .app = std.fmt.comptimePrint("{s}", .{config.application}),
        .org = std.fmt.comptimePrint("{s}", .{config.organization}),
        .size = dvui.Size.cast(.{ .w = config.window_width, .h = config.window_height }),
        .min_size = dvui.Size.cast(.{ .w = config.window_min_width, .h = config.window_min_height }),
    } },
    .frameFn = frame,
};

pub const main = dvui.App.main;
pub const panic = dvui.App.panic;
pub const std_options: std.Options = .{ .logFn = dvui.App.logFn };

/// Gallery state lives for the whole process: caller-owned, no allocation per frame.
var state: gallery.State = .{};

fn frame() !dvui.App.Result {
    dvui.currentWindow().themeSet(gallery.theme(&state));
    if (!state.ready) try state.init(std.heap.page_allocator);
    try gallery.draw(&state);
    return .ok;
}
