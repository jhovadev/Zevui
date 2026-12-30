//! Adapter test root. Each adapter is compiled only when its build flag is on, so
//! `zig build adapters -Denable_zstack=false -Denable_zlucide=false` proves the minimal build.
const opts = @import("zevui_kit_options");

test {
    _ = @import("kit/core/icon.zig");
    _ = @import("kit/core/tokens.zig");
    _ = @import("kit/core/motion.zig");
    if (opts.enable_zlucide) {
        _ = @import("kit/adapters/zlucide/root.zig");
        _ = @import("kit/adapters/zlucide/paths.zig");
        _ = @import("kit/adapters/zlucide/browser.zig");
    }
    if (opts.enable_zstack) {
        _ = @import("kit/adapters/zstack/runtime.zig");
        _ = @import("kit/adapters/zstack/pacer.zig");
        _ = @import("kit/adapters/zstack/hotkeys.zig");
        _ = @import("kit/adapters/zstack/form.zig");
        _ = @import("kit/adapters/zstack/virtual_list.zig");
        _ = @import("kit/adapters/zstack/data_table.zig");
        _ = @import("kit/adapters/zstack/charts.zig");
        _ = @import("kit/adapters/zstack/data_binding.zig");
    }
    if (opts.enable_zstack_data) _ = @import("kit/adapters/zstack/data_query.zig");
}

const std = @import("std");
const dvui = @import("dvui");
const kit = @import("kit/kit.zig");
const ad = @import("kit/dvui/root.zig");

fn provider() kit.icon.Provider {
    return if (opts.enable_zlucide) @import("kit/adapters/zlucide/root.zig").provider else kit.icon.Provider.none;
}

fn renderIconSurfaces(t: *const kit.Tokens) !void {
    var al: kit.feedback.alert.State = .{};
    _ = ad.feedback.alert(@src(), t, 0, &al, .{ .variant = .warning, .dismissible = true }, "Heads up", "Body");
    var cal = kit.data_display.calendar.State.init(.{ .year = 2026, .month = 12, .day = 29 });
    _ = ad.data.calendar(@src(), t, 1, &cal, .{});
    var pw = kit.forms.input.State(32){};
    var edit: [32]u8 = @splat(0);
    _ = ad.inputs.input(@src(), t, 2, &edit, &pw, .{ .type = .password, .clearable = true }, false);
    ad.ui.icon(@src(), t, 3, .search, .md, t.colors.muted_foreground, true);
    _ = ad.ui.iconButton(@src(), t, 4, .x, "Close", t.colors.muted_foreground, true);
    _ = ad.ui.chevron(@src(), t, 5, true, "Toggle details");
}

test "migrated DVUI icons render as TinyVG (or Latin-1 fallback), labelled, with stable ids" {
    for ([_]kit.icon.Provider{ kit.icon.Provider.none, provider() }) |p| {
        var t = kit.Tokens.resolve(.{ .theme = .light });
        t.icons = p;
        dvui.contract.beginFrame();
        try renderIconSurfaces(&t);
        const r = dvui.contract.report();
        try std.testing.expectEqual(@as(usize, 0), r.duplicate_ids);
        try std.testing.expectEqual(@as(usize, 0), r.non_latin1_glyphs);
        try std.testing.expectEqual(@as(usize, 0), r.invalid_tvg);
        try std.testing.expectEqual(@as(usize, 0), r.unlabeled_icon_buttons);
        try std.testing.expect(!r.unbalanced);
        if (p.bytes(.x) != null) try std.testing.expect(r.icons >= 8) else try std.testing.expectEqual(@as(usize, 0), r.icons);
    }
}
