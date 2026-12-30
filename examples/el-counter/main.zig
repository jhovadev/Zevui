const std = @import("std");
const dvui = @import("dvui");
const config = @import("zevui_config");
const zevui = @import("zevui");
const Counter = @import("counter.zig").Counter;

pub const dvui_app: dvui.App = .{
    .config = .{ .options = .{
        .org = "zevui",
        .app = "el-counter",
        .title = std.fmt.comptimePrint("{s}", .{config.title}),
        .size = dvui.Size.cast(.{ .w = config.window_width, .h = config.window_height }),
        .min_size = dvui.Size.cast(.{ .w = config.window_min_width, .h = config.window_min_height }),
    } },
    .frameFn = frame,
};
pub const main = dvui.App.main;
pub const panic = dvui.App.panic;
pub const std_options: std.Options = .{ .logFn = dvui.App.logFn };

var counter: Counter = .{};
var tokens: ?zevui.ui.kit.tokens.Tokens = null;

fn frame() !dvui.App.Result {
    if (tokens == null) {
        tokens = zevui.ui.kit.tokens.Tokens.resolve(.{ .theme = .graphite, .accent = .blue });
        tokens.?.icons = zevui.iconProvider();
    }
    _ = zevui.ui.kit_dvui.el.mount(Counter, &counter, &tokens.?, 1);
    return .ok;
}
