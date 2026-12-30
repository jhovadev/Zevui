//! Headless native showcase: renders every page for each theme to SVG using the kit's
//! display list. Usage: zig build showcase -- <out_dir>
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;

const pages = .{
    .{ "1-actions-forms", @import("page_forms.zig") },
    .{ "2-data-feedback", @import("page_data.zig") },
    .{ "3-shell-overlays", @import("page_shell.zig") },
    .{ "4-ai-elements", @import("page_ai.zig") },
    .{ "5-overlays-utilities", @import("page_more.zig") },
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    var args = init.minimal.args.iterate();
    _ = args.next();
    const out_dir = args.next() orelse "showcase-out";
    const cwd = std.Io.Dir.cwd();
    cwd.createDirPath(io, out_dir) catch {};

    var d = kit.render.display_list.DisplayList.init(gpa);
    defer d.deinit();
    var svg: std.ArrayList(u8) = .empty;
    defer svg.deinit(gpa);

    const appearances = [_]struct { name: []const u8, a: kit.tokens.Appearance }{
        .{ .name = "graphite", .a = .{ .theme = .graphite, .accent = .neutral, .density = .compact } },
        .{ .name = "light-blue", .a = .{ .theme = .light, .accent = .blue, .density = .comfortable } },
    };
    for (appearances) |ap| {
        const t = kit.Tokens.resolve(ap.a);
        inline for (pages) |p| {
            d.reset();
            svg.clearRetainingCapacity();
            const x = Ctx{ .d = &d, .t = &t };
            try p[1].draw(&x);
            try kit.render.svg.render(gpa, &d, 1400, 700, t.colors.background, &svg);
            var name_buf: [256]u8 = undefined;
            const name = try std.fmt.bufPrint(&name_buf, "{s}/{s}-{s}.svg", .{ out_dir, p[0], ap.name });
            try cwd.writeFile(io, .{ .sub_path = name, .data = svg.items });
            std.debug.print("wrote {s} ({d} cmds)\n", .{ name, d.cmds.items.len });
        }
    }
}
