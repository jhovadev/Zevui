//! Offline DVUI contract gate (run with `zig build dvui-contract` in framework/).
//! Built against framework/testing/dvui_contract/dvui.zig, an API-shape mirror of the pinned DVUI.
//! 1) Existing Zevui adapters (known to compile against real DVUI) must compile here: proves fidelity.
//! 2) Kit adapters are then *executed* for every variant/state to catch type and logic errors.
//! Real rendering/event behaviour is verified only by the native gallery (`zig build ui-kit-gallery`).
const std = @import("std");
const kit = @import("kit/kit.zig");
const bridge = @import("kit/core/zevui_bridge.zig");
const ad = struct {
    const button = @import("kit/dvui/button.zig");
    const badge = @import("kit/dvui/badge.zig");
    const feedback = @import("kit/dvui/feedback.zig");
    const forms = @import("kit/dvui/forms.zig");
    const layout = @import("kit/dvui/layout.zig");
    const message = @import("kit/dvui/message.zig");
};

test "existing Zevui DVUI adapters compile against the contract (fidelity)" {
    const components = @import("components.zig");
    const separator = @import("separator.zig");
    const progress = @import("progress.zig");
    const input = @import("input.zig");
    const checkbox_field = @import("checkbox_field.zig");
    const calendar = @import("calendar.zig");
    const style = @import("dvui_style.zig");
    const P = style.palette(.{});
    _ = components.action(@src(), "Open", .primary, P);
    _ = components.iconAction(@src(), "Open", null, .secondary, P);
    separator.draw(@src(), .{});
    progress.draw(@src(), 3, 10, .{});
    var buf: [16:0]u8 = @splat(0);
    _ = input.draw(@src(), &buf, .{ .label = "Name" });
    var checked = false;
    _ = checkbox_field.draw(@src(), &checked, "A", "B");
    var cal = calendar.State.init(.{ .year = 2026, .month = 12, .day = 26 });
    _ = calendar.draw(@src(), &cal, .{});
    _ = style.themeFor(.light);
}

test "kit DVUI adapters run for every appearance and variant" {
    inline for (.{ .graphite, .light, .contrast }) |mode| inline for (.{ .compact, .comfortable }) |density| {
        const t = bridge.tokensFor(.{ .mode = mode, .density = density, .accent = .sky });
        inline for (std.meta.tags(kit.style.Variant)) |v| {
            _ = ad.button.draw(@src(), "Save", .{ .variant = v }, &t, 0);
            _ = ad.button.draw(@src(), "Save", .{ .variant = v, .loading = true }, &t, 1);
            _ = ad.button.draw(@src(), "Save", .{ .variant = v, .full_width = true }, &t, 2);
        }
        _ = ad.button.group(@src(), &.{ "Day", "Week", "Month" }, .{ .variant = .outline }, &t);
        inline for (std.meta.tags(ad.badge.Variant)) |v| ad.badge.draw(@src(), "New", v, &t, 0);
        ad.badge.count(@src(), 120, 99, &t, 0);
        ad.badge.shortcut(@src(), "ctrl+k", .windows, &t, 0);
        var al: kit.feedback.alert.State = .{};
        _ = ad.feedback.alertBox(@src(), &al, .{ .variant = .warning, .dismissible = true }, "Heads up", "Body", &t);
        ad.feedback.progressBar(@src(), std.math.nan(f32), 200, &t);
        ad.feedback.progressBar(@src(), 2, 200, &t);
        ad.feedback.skeletonLines(@src(), 3, 200, 500, &t);
        ad.feedback.spinner(@src(), "Loading", 999, &t);
        var buf: [32:0]u8 = @splat(0);
        var fs: kit.forms.field.State = .{};
        _ = ad.forms.textField(@src(), &buf, &fs, .{ .label = "Email", .rules = &.{ .required, .email } }, &t);
        var c = false;
        _ = ad.forms.checkbox(@src(), &c, "Accept", "Terms", &t);
        var sw = kit.forms.@"switch".State.init(true);
        _ = ad.forms.switchControl(@src(), &sw, "Airplane", false, &t);
        var rg: kit.forms.radio_group.State = .{};
        _ = ad.forms.radioGroup(@src(), &rg, &.{ "A", "B" }, &.{ false, true }, &t);
        var tg: kit.actions.toggle_group.State = .{};
        _ = ad.forms.toggleGroup(@src(), &tg, .single, &.{ "B", "I", "U" }, &t);
        var card = ad.layout.cardBegin(@src(), "Title", "Desc", &t);
        ad.layout.separator(@src(), 100, &t);
        card.deinit();
        inline for (std.meta.tags(kit.data_display.typography.Variant)) |v| ad.layout.text(@src(), v, "Text", &t, 0);
        var tabs: kit.navigation.tabs.State = .{};
        _ = ad.layout.tabList(@src(), &tabs, &.{ "One", "Two" }, &t);
        var acc = kit.layout.accordion.Accordion(3){};
        _ = ad.layout.disclosureHeader(@src(), &acc, 1, "Section", &t);
        _ = ad.layout.breadcrumbs(@src(), &.{ "Home", "Docs", "Kit", "Button", "API" }, 4, &t);
        var pg: kit.navigation.pagination.State = .{ .total = 250, .page_size = 10, .page = 12 };
        _ = ad.layout.pager(@src(), &pg, &t);
        _ = ad.layout.empty(@src(), "No results", "Try again", "Reset", &t);
        ad.message.draw(@src(), .user, "Jhoan Vergara", "Hola", &t, 0);
        ad.message.draw(@src(), .assistant, "Zevui", "¿En qué te ayudo?", &t, 1);
    };
}
