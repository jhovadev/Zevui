const std = @import("std");
const dvui = @import("dvui");
const zevui = @import("zevui");
const el = zevui.ui.kit_dvui.el;
const Counter = @import("counter.zig").Counter;
const Tokens = zevui.ui.kit.tokens.Tokens;

fn frame(c: *Counter, t: *const Tokens, click: ?usize) !bool {
    dvui.contract.beginFrame();
    dvui.contract.click_index = click;
    defer dvui.contract.click_index = null;
    const notified = el.mount(Counter, c, t, 7);
    const r = dvui.contract.report();
    if (r.duplicate_ids != 0 or r.gravity_in_vertical != 0 or r.non_latin1_glyphs != 0 or r.unbalanced) {
        std.debug.print("el contract: {s}\n", .{std.mem.sliceTo(&r.first_problem, 0)});
        return error.ContractViolation;
    }
    return notified;
}

test "counter: idle frames never notify" {
    var c: Counter = .{};
    const t = Tokens.resolve(.{});
    try std.testing.expect(!try frame(&c, &t, null));
    try std.testing.expect(!try frame(&c, &t, null));
}

test "counter: + / - / reset dispatch to listeners and notify once" {
    var c: Counter = .{};
    const t = Tokens.resolve(.{});
    try std.testing.expect(try frame(&c, &t, 1)); // "+"
    try std.testing.expectEqual(@as(i32, 1), c.count);
    try std.testing.expect(try frame(&c, &t, 0)); // "-"
    try std.testing.expect(try frame(&c, &t, 0));
    try std.testing.expectEqual(@as(i32, -1), c.count);
    try std.testing.expectEqual(@as(usize, 3), c.len);
    try std.testing.expect(try frame(&c, &t, 2)); // "Reset" (only present when count != 0)
    try std.testing.expectEqual(@as(i32, 0), c.count);
    try std.testing.expectEqual(@as(usize, 0), c.len);
}

test "counter renders cleanly on every theme with a long history" {
    var c: Counter = .{};
    for (0..20) |_| {
        c.count += 1;
        c.history[c.len % c.history.len] = c.count;
        c.len = @min(c.len + 1, c.history.len);
    }
    for (std.meta.tags(zevui.ui.kit.tokens.ThemeName)) |th| {
        const t = Tokens.resolve(.{ .theme = th });
        _ = try frame(&c, &t, null);
    }
}

const Static = struct {
    pub fn render(_: *Static, cx: *el.Cx(Static)) void {
        const names = [_][]const u8{ "alpha", "beta", "gamma" };
        cx.render(el.col(el.Sx.init().gap(2).p(4).bg(.surface).border1().rounded(.lg), .{
            "plain string child",
            el.icon(.search, .sm),
            el.iconButton(.x, "Close", el.Sx.init(), {}),
            el.row(el.cls("gap-1 items-center"), .{ el.text("a"), el.spacer, el.text("b") }),
            el.each([]const u8, &names, struct {
                fn f(n: []const u8, _: usize) el.Text {
                    return el.text(n);
                }
            }.f),
            el.button("disabled", el.cls("disabled bg-primary"), struct {
                fn f(_: *Static, _: *el.Cx(Static)) void {
                    @panic("disabled button must not fire");
                }
            }.f),
            null,
        }));
    }
};

test "el: strings, icons, spacers, lists, null children and disabled buttons" {
    var s: Static = .{};
    const t = Tokens.resolve(.{});
    dvui.contract.beginFrame();
    dvui.contract.click_index = 1; // the disabled button (icon button is 0)
    defer dvui.contract.click_index = null;
    try std.testing.expect(!el.mount(Static, &s, &t, 3));
    const r = dvui.contract.report();
    try std.testing.expectEqual(@as(usize, 0), r.duplicate_ids);
    try std.testing.expectEqual(@as(usize, 0), r.unlabeled_icon_buttons);
    try std.testing.expect(!r.unbalanced);
}
