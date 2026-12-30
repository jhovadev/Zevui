//! Offline gallery gate: every category page, under every theme (7) and both densities, rendered
//! against the DVUI API contract while clicking every button index in turn. Asserts per frame:
//! zero duplicate widget ids, zero `gravity_y` inside vertical parents, zero non-Latin-1 glyphs,
//! balanced widget nesting; and zero leaks via std.testing.allocator. Also checks the catalog is 86.
const std = @import("std");
const dvui = @import("dvui");
const gallery = @import("gallery.zig");
const zevui = @import("zevui");

fn frameOk(s: *gallery.State) !void {
    dvui.contract.beginFrame();
    try gallery.draw(s);
    const r = dvui.contract.report();
    if (r.duplicate_ids != 0 or r.gravity_in_vertical != 0 or r.non_latin1_glyphs != 0 or r.unbalanced) {
        std.debug.print("\\ncategory={s} page={d} theme={s} click={?d}: dup={d} gravity={d} glyph={d} unbalanced={} first: {s}\\n", .{ @tagName(s.category), s.page, @tagName(s.appearance.theme), dvui.contract.click_index, r.duplicate_ids, r.gravity_in_vertical, r.non_latin1_glyphs, r.unbalanced, std.mem.sliceTo(&r.first_problem, 0) });
        return error.ContractViolation;
    }
}

test "catalog lists exactly the 86 unique components" {
    try std.testing.expectEqual(@as(usize, 86), gallery.catalog.len);
    for (gallery.catalog, 0..) |a, i| for (gallery.catalog[i + 1 ..]) |b| try std.testing.expect(!std.mem.eql(u8, a.name, b.name));
}

test "every page x theme x density renders cleanly" {
    var s: gallery.State = .{};
    try s.init(std.testing.allocator);
    defer s.deinit();
    const ThemeName = zevui.ui.kit.tokens.ThemeName;
    for (std.meta.tags(ThemeName)) |th| for ([_]zevui.ui.kit.tokens.Density{ .compact, .comfortable }) |de| {
        s.appearance = .{ .theme = th, .density = de, .accent = .blue };
        for (std.meta.tags(gallery.Category)) |cat| {
            const pages: u8 = switch (cat) {
                .forms, .layout, .overlays => 3,
                .data => 4,
                .feedback => 2,
                .ai => 5,
                .workbench => 5,
                else => 1,
            };
            for (0..pages) |p| {
                s.category = cat;
                s.page = @intCast(p);
                try frameOk(&s);
            }
        }
    };
}

test "clicking every control on every page keeps the frame valid (opens popups and modals)" {
    var s: gallery.State = .{};
    try s.init(std.testing.allocator);
    defer s.deinit();
    defer dvui.contract.click_index = null;
    for (std.meta.tags(gallery.Category)) |cat| {
        const pages: u8 = switch (cat) {
            .forms, .layout, .overlays => 3,
            .data => 4,
            .feedback => 2,
            .ai => 5,
            else => 1,
        };
        for (0..pages) |p| for (0..90) |k| {
            s.category = cat;
            s.page = @intCast(p);
            // close any modal opened by a previous click so the page itself is exercised
            if (s.dialog.isOpen()) _ = s.dialog.close(.programmatic);
            if (s.sheet.m.isOpen()) _ = s.sheet.close(.programmatic);
            if (s.drawer.m.isOpen()) _ = s.drawer.m.requestClose(.programmatic);
            dvui.contract.click_index = k;
            try frameOk(&s);
            // a second frame renders the state the click produced (open popup/modal)
            dvui.contract.click_index = null;
            try frameOk(&s);
        };
    }
    s.appearance = .{};
}

test "typing into every text entry mirrors into the models" {
    var s: gallery.State = .{};
    try s.init(std.testing.allocator);
    defer s.deinit();
    defer dvui.contract.type_text = null;
    dvui.contract.type_text = "zig";
    for (std.meta.tags(gallery.Category)) |cat| for (0..5) |p| {
        s.category = cat;
        s.page = @intCast(p);
        try frameOk(&s);
    };
    try std.testing.expectEqualStrings("zig", s.name.text());
}

test "workbench: palette overlay, icon provider and every workbench page render cleanly" {
    var s: gallery.State = .{};
    try s.init(std.testing.allocator);
    defer s.deinit();
    s.category = .workbench;
    for (0..5) |p| {
        s.page = @intCast(p);
        try frameOk(&s);
        dvui.contract.click_index = 0;
        try frameOk(&s);
        dvui.contract.click_index = null;
    }
    s.wb.openPalette();
    try frameOk(&s);
    try std.testing.expect(s.wb.palette_open);
    s.wb.closePalette();
    if (zevui.features.zlucide) {
        dvui.contract.beginFrame();
        try gallery.draw(&s);
        try std.testing.expect(dvui.contract.report().icons > 0);
        try std.testing.expectEqual(@as(usize, 0), dvui.contract.report().unlabeled_icon_buttons);
        try std.testing.expectEqual(@as(usize, 0), dvui.contract.report().invalid_tvg);
    }
}
