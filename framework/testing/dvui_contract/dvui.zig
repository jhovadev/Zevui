//! DVUI *API-shape contract* for offline compile checks. NOT a renderer and NOT shipped.
//! Every declaration here mirrors a call shape already used by Zevui code that compiles
//! against the pinned DVUI (4ed19f8…): framework/src/ui/*.zig and the repository's DVUI example apps.
//! `zig build dvui-contract` (framework/) proves the existing adapters compile against this file, so
//! kit adapters that compile here use only call shapes Zevui already exercises.
//! It cannot prove semantics (layout, events); that requires the real DVUI window gate.
const std = @import("std");

pub const Color = struct { r: u8, g: u8, b: u8, a: u8 = 255 };
pub const ColorOrGradient = union(enum) { color: Color };
pub const Point = struct { x: f32 = 0, y: f32 = 0 };
pub const Rect = struct {
    x: f32 = 0,
    y: f32 = 0,
    w: f32 = 0,
    h: f32 = 0,
    pub fn all(v: f32) Rect {
        return .{ .x = v, .y = v, .w = v, .h = v };
    }
    pub fn intersect(a: Rect, b: Rect) Rect {
        const x = @max(a.x, b.x);
        const y = @max(a.y, b.y);
        return .{ .x = x, .y = y, .w = @max(0, @min(a.x + a.w, b.x + b.w) - x), .h = @max(0, @min(a.y + a.h, b.y + b.h) - y) };
    }
    pub fn contains(r: Rect, p: Point) bool {
        return p.x >= r.x and p.x < r.x + r.w and p.y >= r.y and p.y < r.y + r.h;
    }
};
pub const Size = struct {
    w: f32 = 0,
    h: f32 = 0,
    pub fn width(v: f32) Size {
        return .{ .w = v };
    }
    pub fn cast(v: anytype) Size {
        return .{ .w = @floatFromInt(v.w), .h = @floatFromInt(v.h) };
    }
};
pub const Corners = struct {
    r: f32 = 0,
    pub fn round(v: f32) Corners {
        return .{ .r = v };
    }
};
pub const Font = struct {
    id: Id = .body,
    pub const Id = enum { body, heading, title };
    pub fn theme(id: Id) Font {
        return .{ .id = id };
    }
};
pub const Options = struct {
    id_extra: usize = 0,
    background: bool = false,
    color_fill: ?ColorOrGradient = null,
    color_text: ?ColorOrGradient = null,
    color_border: ?ColorOrGradient = null,
    border: ?Rect = null,
    corners: ?Corners = null,
    padding: ?Rect = null,
    margin: ?Rect = null,
    min_size_content: ?Size = null,
    expand: ?enum { none, horizontal, vertical, both } = null,
    gravity_x: ?f32 = null,
    gravity_y: ?f32 = null,
    color_fill_hover: ?ColorOrGradient = null,
    color_fill_press: ?ColorOrGradient = null,
    font: ?Font = null,
    label: ?struct { text: []const u8 } = null,
};

// ---------------------------------------------------------------- contract checker
pub const contract = struct {
    pub const Report = struct { widgets: usize = 0, duplicate_ids: usize = 0, gravity_in_vertical: usize = 0, non_latin1_glyphs: usize = 0, icons: usize = 0, invalid_tvg: usize = 0, unlabeled_icon_buttons: usize = 0, unbalanced: bool = false, first_problem: [160]u8 = @splat(0) };
    const cap = 1 << 14;
    var ids: [cap]u64 = @splat(0);
    var stack: [64]Frame = undefined;
    var depth: usize = 0;
    var rep: Report = .{};
    var buttons: usize = 0;
    /// When set, the N-th button of the frame reports a click (drives every interactive path).
    pub var click_index: ?usize = null;
    /// When set, the next text entries report an edit and receive this text.
    pub var type_text: ?[]const u8 = null;
    const Frame = struct { id: u64, vertical: bool };

    pub fn beginFrame() void {
        ids = @splat(0);
        depth = 1;
        stack[0] = .{ .id = 0x9e3779b97f4a7c15, .vertical = true };
        rep = .{};
        buttons = 0;
    }
    pub fn report() Report {
        var r = rep;
        r.unbalanced = depth != 1;
        return r;
    }
    fn note(comptime fmt: []const u8, args: anytype) void {
        if (rep.first_problem[0] == 0) _ = std.fmt.bufPrint(rep.first_problem[0 .. rep.first_problem.len - 1], fmt, args) catch {};
    }
    fn register(src: std.builtin.SourceLocation, o: Options) u64 {
        if (depth == 0) beginFrame();
        const parent = stack[depth - 1];
        var h = std.hash.Wyhash.init(parent.id);
        h.update(src.file);
        h.update(std.mem.asBytes(&src.line));
        h.update(std.mem.asBytes(&src.column));
        h.update(std.mem.asBytes(&o.id_extra));
        const id = h.final() | 1;
        rep.widgets += 1;
        var slot: usize = @intCast(id % cap);
        while (ids[slot] != 0) : (slot = (slot + 1) % cap) {
            if (ids[slot] == id) {
                rep.duplicate_ids += 1;
                note("duplicate id at {s}:{d}:{d} id_extra={d}", .{ src.file, src.line, src.column, o.id_extra });
                break;
            }
        } else ids[slot] = id;
        if (o.gravity_y != null and parent.vertical) {
            rep.gravity_in_vertical += 1;
            note("gravity_y inside vertical parent at {s}:{d}", .{ src.file, src.line });
        }
        return id;
    }
    fn push(id: u64, vertical: bool) void {
        stack[depth] = .{ .id = id, .vertical = vertical };
        depth += 1;
    }
    fn pop() void {
        if (depth > 1) depth -= 1;
    }
    fn tinyvg(src: std.builtin.SourceLocation, bytes: []const u8) void {
        rep.icons += 1;
        if (bytes.len < 8 or bytes[0] != 0x72 or bytes[1] != 0x56 or bytes[2] != 1) {
            rep.invalid_tvg += 1;
            note("invalid TinyVG at {s}:{d}", .{ src.file, src.line });
        }
    }
    fn glyphs(src: std.builtin.SourceLocation, text: []const u8) void {
        var it = (std.unicode.Utf8View.init(text) catch {
            rep.non_latin1_glyphs += 1;
            return;
        }).iterator();
        while (it.nextCodepoint()) |cp| if (cp > 0xff) {
            rep.non_latin1_glyphs += 1;
            note("glyph U+{X} at {s}:{d}", .{ cp, src.file, src.line });
            return;
        };
    }
};

pub const WidgetData = struct {
    pub const Scaled = struct { r: Rect = .{ .w = 10, .h = 10 } };
    pub fn borderRectScale(_: *const WidgetData) Scaled {
        return .{};
    }
};
pub const BoxWidget = struct {
    wd: WidgetData = .{},
    pub fn deinit(_: *BoxWidget) void {
        contract.pop();
    }
    pub fn data(self: *BoxWidget) *WidgetData {
        return &self.wd;
    }
};
var box_storage: [64]BoxWidget = @splat(.{});
pub fn box(src: std.builtin.SourceLocation, init: struct { dir: enum { horizontal, vertical } = .horizontal }, o: Options) *BoxWidget {
    const id = contract.register(src, o);
    contract.push(id, init.dir == .vertical);
    return &box_storage[contract.depth - 1];
}
pub fn label(src: std.builtin.SourceLocation, comptime fmt: []const u8, args: anytype, o: Options) void {
    _ = contract.register(src, o);
    var buf: [1024]u8 = undefined;
    contract.glyphs(src, std.fmt.bufPrint(&buf, fmt, args) catch buf[0..0]);
}
pub fn button(src: std.builtin.SourceLocation, text: []const u8, _: struct {}, o: Options) bool {
    _ = contract.register(src, o);
    contract.glyphs(src, text);
    defer contract.buttons += 1;
    return if (contract.click_index) |k| k == contract.buttons else false;
}
pub fn checkbox(src: std.builtin.SourceLocation, target: *bool, text: ?[]const u8, o: Options) bool {
    _ = contract.register(src, o);
    if (text) |s| contract.glyphs(src, s);
    defer contract.buttons += 1;
    if (contract.click_index) |k| if (k == contract.buttons) {
        target.* = !target.*;
        return true;
    };
    return false;
}
pub const TextEntryWidget = struct {
    text_changed: bool = false,
    pub fn deinit(_: *TextEntryWidget) void {}
};
var entry_storage: TextEntryWidget = .{};
pub const TextEntryInit = struct {
    text: union(enum) {
        buffer: []u8,
        array_list: struct { backing: *std.ArrayList(u8), allocator: std.mem.Allocator, limit: usize },
    },
    placeholder: ?[]const u8 = null,
    password_char: ?[]const u8 = null,
    multiline: bool = false,
};
pub fn textEntry(src: std.builtin.SourceLocation, init: TextEntryInit, o: Options) *TextEntryWidget {
    _ = contract.register(src, o);
    if (init.placeholder) |p| contract.glyphs(src, p);
    entry_storage.text_changed = false;
    if (contract.type_text) |t| switch (init.text) {
        .buffer => |b| if (b.len > 0) {
            const n = @min(t.len, b.len - 1);
            @memcpy(b[0..n], t[0..n]);
            b[n] = 0;
            entry_storage.text_changed = true;
        },
        .array_list => {},
    };
    return &entry_storage;
}
pub const IconRenderOptions = struct { fill_color: ?ColorOrGradient = null, stroke_color: ?ColorOrGradient = null, stroke_width: ?f32 = null };
pub fn buttonIcon(src: std.builtin.SourceLocation, name: []const u8, tvg_bytes: []const u8, _: struct {}, _: IconRenderOptions, o: Options) bool {
    _ = contract.register(src, o);
    contract.tinyvg(src, tvg_bytes);
    const has_label = if (o.label) |l| std.mem.trim(u8, l.text, " ").len > 0 else std.mem.trim(u8, name, " ").len > 0;
    if (!has_label) {
        contract.rep.unlabeled_icon_buttons += 1;
        contract.note("icon button without accessible label at {s}:{d}", .{ src.file, src.line });
    }
    defer contract.buttons += 1;
    return if (contract.click_index) |k| k == contract.buttons else false;
}
pub fn icon(src: std.builtin.SourceLocation, _: []const u8, tvg_bytes: []const u8, _: IconRenderOptions, o: Options) void {
    _ = contract.register(src, o);
    contract.tinyvg(src, tvg_bytes);
}
pub fn tooltip(src: std.builtin.SourceLocation, _: struct { active_rect: Rect, delay: ?i32 = null }, comptime fmt: []const u8, args: anytype, o: Options) void {
    _ = contract.register(src, o);
    var buf: [512]u8 = undefined;
    contract.glyphs(src, std.fmt.bufPrint(&buf, fmt, args) catch buf[0..0]);
}
pub fn clipGet() Rect {
    return .{ .w = 4096, .h = 4096 };
}
pub const Window = struct {
    mouse_pt: Point = .{ .x = 5, .y = 5 },
    pub fn themeSet(_: *Window, _: Theme) void {}
};
var window: Window = .{};
pub fn currentWindow() *Window {
    return &window;
}
pub fn refresh(_: ?*Window, _: std.builtin.SourceLocation, _: ?u64) void {}

/// Grid: the scrolling container used by the CSV example (`rows`, `scroll_opts`, `colHeader`, `cell`, `rowsVisible`).
pub const GridWidget = struct {
    rows: usize = 0,
    pub const Cell = struct { col: usize, row: usize = 0 };
    pub fn deinit(_: *GridWidget) void {
        contract.pop();
    }
    pub fn colHeader(_: *GridWidget, c: struct { col: usize }, o: Options) *BoxWidget {
        var oo = o;
        oo.id_extra = o.id_extra +% c.col *% 7919 +% 1;
        const id = contract.register(@src(), oo);
        contract.push(id, true);
        return &box_storage[contract.depth - 1];
    }
    pub fn cell(_: *GridWidget, c: Cell, o: Options) *BoxWidget {
        var oo = o;
        oo.id_extra = o.id_extra +% c.col *% 7919 +% c.row *% 104729 +% 2;
        const id = contract.register(@src(), oo);
        contract.push(id, true);
        return &box_storage[contract.depth - 1];
    }
    pub fn rowsVisible(g: *GridWidget) struct { usize, usize } {
        return .{ 0, g.rows };
    }
};
var grid_storage: GridWidget = .{};
pub fn grid(src: std.builtin.SourceLocation, init: struct { rows: usize = 0, scroll_opts: struct { horizontal: enum { none, auto, show } = .none } = .{} }, o: Options) *GridWidget {
    const id = contract.register(src, o);
    contract.push(id, true);
    grid_storage = .{ .rows = init.rows };
    return &grid_storage;
}

pub const Theme = struct {
    pub const builtin = struct {
        pub const adwaita_light: Theme = .{};
        pub const adwaita_dark: Theme = .{};
    };
};
