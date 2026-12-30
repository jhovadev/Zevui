//! Composition examples — integration tests showing how components build on each other
//! exactly as an application would wire them (caller-owned state, explicit allocators).
const std = @import("std");
const kit = @import("zevui_ui_kit");

/// Dialog > Header > Field(Label + Input) > Footer(ButtonGroup(Button, Button))
const ProfileDialog = struct {
    dialog: kit.overlays.dialog.State = .{},
    name: kit.forms.input.State(64) = .{},
    name_field: kit.forms.field.State = .{},
    const rules = [_]kit.forms.field.Rule{ .required, .{ .min_len = 3 } };

    fn submit(p: *ProfileDialog) bool {
        if (!p.name_field.submit(&rules, p.name.text())) return false; // dialog stays open
        return p.dialog.close(.confirm);
    }
};

test "dialog + field + input + button group compose" {
    var p = ProfileDialog{};
    p.dialog.open();
    p.dialog.m.focus_count = 3; // input, cancel, save
    try std.testing.expect(!p.submit());
    try std.testing.expect(p.dialog.isOpen() and p.name_field.showError());
    _ = p.name.typeText(.{}, "Jhoan");
    p.name_field.change(&ProfileDialog.rules, p.name.text());
    try std.testing.expect(!p.name_field.showError());
    try std.testing.expectEqual(@as(usize, 1), p.dialog.m.tab(false));
    try std.testing.expect(p.submit());
    try std.testing.expectEqual(kit.primitives.modal.CloseReason.confirm, p.dialog.m.last_reason.?);
    // footer geometry: joined buttons
    try std.testing.expect(kit.actions.button_group.corners(0, 2, .horizontal).tl);
}

test "chat = message scroller + messages + prompt input + checkpoint + tool" {
    const gpa = std.testing.allocator;
    var chat = kit.ai.chat.Chat{};
    defer chat.deinit(gpa);
    var composer = kit.ai.prompt_input.PromptInput(256){};
    var cps = kit.ai.checkpoint.List(4){};
    chat.scroll.setViewport(400);

    _ = composer.text.insert("Instala button y dialog");
    try std.testing.expectEqual(kit.ai.prompt_input.PromptInput(256).KeyResult.submit, composer.enter(false, chat.status));
    try chat.send(gpa, composer.text.text());
    composer.clearAfterSubmit(chat.text(0));
    cps.create("antes", chat.len() - 1, 0);
    try std.testing.expectEqual(kit.ai.prompt_input.ButtonMode.stop, composer.button(chat.status));

    var call = kit.ai.tool.Call{ .id = 1, .name = "registry.resolve" };
    try std.testing.expect(kit.ai.tool.advance(&call, .input_available, 1));
    try std.testing.expect(kit.ai.tool.advance(&call, .output_available, 5));
    try chat.delta(gpa, "Listo.");
    chat.finish(true);

    // measured heights → virtualized window; new content keeps the view pinned
    var hs: [2]f32 = .{ 40, 300 };
    try chat.scroll.setHeights(gpa, &hs, 8);
    try std.testing.expect(chat.scroll.scroll.atBottom());
    // restore checkpoint after confirmation click (two-step)
    try std.testing.expectEqual(@as(?usize, null), cps.restore(0));
    chat.truncate(cps.restore(0).?);
    try std.testing.expectEqual(@as(usize, 1), chat.len());
}

test "date picker = calendar + popover placement + text parse" {
    const o = kit.data_display.calendar.Options{ .min = .{ .year = 2026, .month = 1, .day = 1 } };
    var dp = kit.forms.date_picker.State.init(.{ .year = 2026, .month = 12, .day = 26 });
    dp.toggle();
    const pop = kit.overlays.popover.layout(.{ .x = 10, .y = 560, .w = 200, .h = 28 }, .{ .w = 280, .h = 300 }, .{ .w = 800, .h = 600 }, .{});
    try std.testing.expectEqual(kit.geometry.Side.top, pop.side); // flips above near the bottom edge
    dp.cal.key(o, .right);
    dp.pick(o, dp.cal.focus);
    try std.testing.expectEqualStrings("2026-12-27", dp.text.text());
    dp.text.setText("2025-12-31");
    dp.commitText(o);
    try std.testing.expect(dp.invalid_text); // before min
}

test "data table = table layout + pagination + selection + checkbox header" {
    const gpa = std.testing.allocator;
    const Row = struct { n: u32 };
    const T = kit.data_display.data_table.DataTable(Row);
    const f = struct {
        fn txt(r: *const Row, b: []u8) []const u8 {
            return std.fmt.bufPrint(b, "{d}", .{r.n}) catch "";
        }
    };
    var rows: [25]Row = undefined;
    for (&rows, 0..) |*r, i| r.n = @intCast(i);
    const cols = [_]T.Column{.{ .id = "n", .header = "N", .text = f.txt }};
    var dt = try T.init(gpa, &rows, &cols);
    defer dt.deinit(gpa);
    dt.page.page_size = 10;
    dt.page.next();
    dt.page.next();
    try std.testing.expectEqual(@as(usize, 5), dt.pageRows().len);
    dt.toggleAllFiltered();
    try std.testing.expectEqual(kit.forms.checkbox.Value.checked, kit.forms.checkbox.aggregate(&.{ dt.selection.isSelected(0), dt.selection.isSelected(24) }));
    var pb: [12]kit.navigation.pagination.Item = undefined;
    try std.testing.expectEqual(@as(usize, 3), kit.navigation.pagination.items(dt.page.page, dt.page.pages(), 1, &pb).len);
}
