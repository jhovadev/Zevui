//! `el` — a GPUI-flavoured declarative element layer on top of DVUI.
//!
//! GPUI (Rust)                          ZevUI `el` (Zig)
//! -----------------------------------  ------------------------------------------------
//! `impl Render for Counter`            `pub fn render(self: *Counter, cx: *el.Cx(Counter)) void`
//! `div().flex().gap_2().child(..)`     `el.div(Sx.init().flex().gap(2), .{ ... })`
//!                                      or `el.div(cls("flex gap-2"), .{ ... })` (comptime)
//! `.child("text")` / `format!`         `"text"` / `el.textf("{d}", .{n})`
//! `.id("inc").on_click(cx.listener(..))` `el.button("+", sx, Counter.inc).key("inc")`
//! `.hover(|s| s.bg(..))`               `.hoverBg(.muted)` / `"hover:bg-muted"`
//! `cx.notify()`                        `cx.notify()` → one `dvui.refresh`, 0 idle frames
//!
//! The tree is a comptime-shaped tuple of stack values rebuilt each frame: no allocator,
//! no hidden global state. Children inherit text color/size like GPUI. IDs are the
//! frame-order sequence unless a stable `.key("..")` is given (use keys inside lists).
const std = @import("std");
const dvui = @import("dvui");
const ui = @import("ui.zig");
const sxm = @import("../core/sx.zig");
const Tokens = @import("../core/tokens.zig").Tokens;
const Color = @import("../core/color.zig").Color;
const icon_port = @import("../core/icon.zig");

pub const Sx = sxm.Sx;
pub const Role = sxm.Role;
pub const cls = sxm.cls;

/// Inherited render context passed from a parent element to its children.
pub const Parent = struct {
    dir: sxm.Dir = .col,
    items: sxm.Align = .start,
    color: ?Color = null,
    size: sxm.TextSize = .base,
    disabled: bool = false,
};

/// Per-view context, the analogue of GPUI's `Context<V>`.
pub fn Cx(comptime V: type) type {
    return struct {
        const Self = @This();
        pub const View = V;
        view: *V,
        t: *const Tokens,
        seq: usize = 0,
        base: usize = 0,
        notified: bool = false,

        /// Request exactly one redraw (state changed). Never schedules idle frames.
        pub fn notify(cx: *Self) void {
            if (!cx.notified) dvui.refresh(null, @src(), null);
            cx.notified = true;
        }
        pub fn nextId(cx: *Self) usize {
            cx.seq += 1;
            return cx.base +% cx.seq *% 0x9e37;
        }
        pub fn render(cx: *Self, node: anytype) void {
            renderNode(cx, node, .{});
        }
        // --- immediate-mode escape hatch (same styling, imperative control flow) ---
        pub fn open(cx: *Self, sx: Sx, p: Parent) Open {
            return openBox(cx, sx, p, null);
        }
        pub fn color(cx: *const Self, r: Role) Color {
            return sxm.resolveRole(cx.t, r);
        }
    };
}

/// Run one frame of `view.render(&cx)`. Returns true when the view called `notify`.
pub fn mount(comptime V: type, view: *V, t: *const Tokens, id_base: usize) bool {
    var cx: Cx(V) = .{ .view = view, .t = t, .base = id_base };
    view.render(&cx);
    return cx.notified;
}

// ---------------------------------------------------------------------------------------
// Node constructors
// ---------------------------------------------------------------------------------------

pub fn Div(comptime Children: type) type {
    return struct {
        pub const el_kind = .div;
        sx: Sx,
        children: Children,
        k: ?[]const u8 = null,
        pub fn key(self: @This(), k: []const u8) @This() {
            var o = self;
            o.k = k;
            return o;
        }
    };
}
/// `div(sx, .{ children... })` — children may be nodes, string literals, or `null`.
pub fn div(sx: Sx, children: anytype) Div(@TypeOf(children)) {
    return .{ .sx = sx, .children = children };
}
pub fn row(sx: Sx, children: anytype) Div(@TypeOf(children)) {
    return .{ .sx = sx.flex(), .children = children };
}
pub fn col(sx: Sx, children: anytype) Div(@TypeOf(children)) {
    return .{ .sx = sx.flexCol(), .children = children };
}

pub const Text = struct {
    pub const el_kind = .text;
    s: []const u8,
    sx: Sx = .{},
    pub fn style(self: Text, sx: Sx) Text {
        var o = self;
        o.sx = sx;
        return o;
    }
};
pub fn text(s: []const u8) Text {
    return .{ .s = s };
}

pub fn Textf(comptime f: []const u8, comptime Args: type) type {
    return struct {
        pub const el_kind = .textf;
        pub const format = f;
        args: Args,
        sx: Sx = .{},
        pub fn style(self: @This(), sx: Sx) @This() {
            var o = self;
            o.sx = sx;
            return o;
        }
    };
}
pub fn textf(comptime f: []const u8, args: anytype) Textf(f, @TypeOf(args)) {
    return .{ .args = args };
}

/// Clickable element. `handler` is `fn (*V, *Cx(V)) void` (GPUI `cx.listener`), or `{}`
/// to only read the click via `cx` state.
pub fn Button(comptime H: type) type {
    return struct {
        pub const el_kind = .button;
        label: []const u8,
        sx: Sx,
        handler: H,
        k: ?[]const u8 = null,
        aria: ?[]const u8 = null,
        pub fn key(self: @This(), k: []const u8) @This() {
            var o = self;
            o.k = k;
            return o;
        }
    };
}
/// Function values are comptime-only in Zig; store them as pointers so nodes are runtime data.
fn HandlerOf(comptime H: type) type {
    return if (@typeInfo(H) == .@"fn") *const H else H;
}
fn handlerOf(handler: anytype) HandlerOf(@TypeOf(handler)) {
    return if (@typeInfo(@TypeOf(handler)) == .@"fn") &handler else handler;
}
pub fn button(label: []const u8, sx: Sx, handler: anytype) Button(HandlerOf(@TypeOf(handler))) {
    return .{ .label = label, .sx = sx, .handler = handlerOf(handler) };
}

pub fn IconButton(comptime H: type) type {
    return struct {
        pub const el_kind = .icon_button;
        id: icon_port.IconId,
        label: []const u8,
        sx: Sx,
        handler: H,
    };
}
/// Icon-only button; `label` is mandatory (accessible name + tooltip fallback).
pub fn iconButton(id: icon_port.IconId, label: []const u8, sx: Sx, handler: anytype) IconButton(HandlerOf(@TypeOf(handler))) {
    return .{ .id = id, .label = label, .sx = sx, .handler = handlerOf(handler) };
}

pub const IconNode = struct {
    pub const el_kind = .icon;
    id: icon_port.IconId,
    size: icon_port.Size = .md,
    color: ?Role = null,
};
pub fn icon(id: icon_port.IconId, size: icon_port.Size) IconNode {
    return .{ .id = id, .size = size };
}

pub fn When(comptime N: type) type {
    return struct {
        pub const el_kind = .when;
        on: bool,
        node: N,
    };
}
/// Conditional child (`{cond && <X/>}` in JSX).
pub fn when(on: bool, node: anytype) When(@TypeOf(node)) {
    return .{ .on = on, .node = node };
}

pub fn Each(comptime Item: type, comptime f: anytype) type {
    return struct {
        pub const el_kind = .each;
        pub const build = f;
        items: []const Item,
    };
}
/// List rendering (`items.map(..)` in JSX). `f(item, index)` returns a node; give it a
/// `.key(..)` when items can be reordered.
pub fn each(comptime Item: type, items: []const Item, comptime f: anytype) Each(Item, f) {
    return .{ .items = items };
}

pub const Spacer = struct {
    pub const el_kind = .spacer;
};
pub const spacer: Spacer = .{};

// ---------------------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------------------

pub const Open = struct {
    box: ui.Box,
    parent: Parent,
    justify: sxm.Align,
    gap_px: f32,
    count: usize = 0,
    ids: struct { base: usize, seq: *usize },

    fn spacerBox(o: *Open, expand: bool, size_px: f32) void {
        o.ids.seq.* += 1;
        var opt: ui.Opt = .{};
        opt.id_extra = o.ids.base +% o.ids.seq.* *% 0x9e37;
        if (expand) opt.expand = if (o.parent.dir == .row) .horizontal else .vertical;
        if (size_px > 0) opt.min_size_content = if (o.parent.dir == .row) .{ .w = size_px, .h = 0 } else .{ .w = 0, .h = size_px };
        opt.border = .all(0);
        var b = dvui.box(@src(), .{}, opt);
        b.deinit();
    }
    /// Call before each child when driving an `Open` imperatively.
    pub fn beforeChild(o: *Open) void {
        if (o.count > 0 and o.gap_px > 0) o.spacerBox(false, o.gap_px);
        o.count += 1;
    }
    pub fn end(o: *Open) void {
        if (o.justify == .center) o.spacerBox(true, 0);
        o.box.deinit();
    }
};

fn openBox(cx: anytype, sx: Sx, p: Parent, key: ?[]const u8) Open {
    const t = cx.t;
    var o = baseOpts(t, sx, p);
    o.id_extra = if (key) |k| cx.base +% std.hash.Wyhash.hash(0, k) else cx.nextId();
    var inherited = p;
    inherited.dir = sx.dir;
    inherited.items = sx.items;
    if (sx.color) |c| inherited.color = sxm.resolvePaint(t, c);
    if (sx.size != .base) inherited.size = sx.size;
    inherited.disabled = p.disabled or sx.disabled;
    const b = dvui.box(@src(), .{ .dir = if (sx.dir == .row) .horizontal else .vertical }, o);
    var op: Open = .{ .box = b, .parent = inherited, .justify = sx.justify, .gap_px = sx.gap_px, .ids = .{ .base = cx.base, .seq = &cx.seq } };
    if (sx.justify == .center or sx.justify == .end) op.spacerBox(true, 0);
    return op;
}

fn fontFor(z: sxm.TextSize) ui.Font {
    return switch (z) {
        .sm, .base => .body,
        .lg, .xl => .heading,
        .xl2, .xl3 => .title,
    };
}

fn baseOpts(t: *const Tokens, sx: Sx, p: Parent) ui.Opt {
    var s: ui.Style = .{
        .radius = sx.radiusPx(t),
        .min_w = sx.min_w,
        .min_h = sx.min_h,
        .font = fontFor(if (sx.size != .base) sx.size else p.size),
    };
    if (sx.fill) |f| s.fill = sxm.resolvePaint(t, f);
    if (sx.stroke) |c| {
        s.border = sxm.resolvePaint(t, c);
        s.bw = ui.Pad.all(sx.border_px);
    }
    if (sx.pad) |e| s.pad = .{ .l = e.l, .t = e.t, .r = e.r, .b = e.b };
    if (sx.margin) |e| s.margin = .{ .l = e.l, .t = e.t, .r = e.r, .b = e.b };
    s.expand = switch (sx.expand) {
        .none => .none,
        .horizontal => .horizontal,
        .vertical => .vertical,
        .both => .both,
    };
    const disabled = p.disabled or sx.disabled;
    if (sx.color) |c| s.text = sxm.resolvePaint(t, c) else if (p.color) |c| s.text = c;
    if (disabled) {
        if (s.text) |c| s.text = ui.dim(t, c, 0.5);
        if (s.fill) |c| s.fill = ui.dim(t, c, 0.5);
    }
    var o = ui.opts(t, 0, s);
    // Cross-axis alignment from the parent (`items-*`).
    const g: ?f32 = switch (p.items) {
        .start => null,
        .center => 0.5,
        .end => 1.0,
    };
    if (g) |v| switch (p.dir) {
        .row => o.gravity_y = v,
        .col => if (@hasField(ui.Opt, "gravity_x")) {
            o.gravity_x = v;
        },
    };
    if (!disabled) {
        if (sx.fill_hover) |h| if (@hasField(ui.Opt, "color_fill_hover")) {
            o.color_fill_hover = ui.dc(t, sxm.resolvePaint(t, h));
        };
        if (sx.fill_press) |h| if (@hasField(ui.Opt, "color_fill_press")) {
            o.color_fill_press = ui.dc(t, sxm.resolvePaint(t, h));
        };
    }
    return o;
}

fn isString(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .pointer => |ptr| switch (ptr.size) {
            .one => switch (@typeInfo(ptr.child)) {
                .array => |a| a.child == u8,
                else => false,
            },
            .slice => ptr.child == u8,
            else => false,
        },
        else => false,
    };
}

fn callHandler(cx: anytype, h: anytype) void {
    const H = @TypeOf(h);
    if (H == void) return;
    if (@typeInfo(H) == .optional) {
        if (h) |f| f(cx.view, cx);
        return;
    }
    h(cx.view, cx);
}

/// Render any node / string / tuple-of-children with the given inherited context.
pub fn renderNode(cx: anytype, node: anytype, p: Parent) void {
    const N = @TypeOf(node);
    if (N == @TypeOf(null) or N == void) return;
    if (comptime isString(N)) return renderNode(cx, text(node), p);
    if (@typeInfo(N) == .optional) {
        if (node) |n| renderNode(cx, n, p);
        return;
    }
    if (@typeInfo(N) == .@"struct" and @typeInfo(N).@"struct".is_tuple) {
        inline for (node) |child| renderNode(cx, child, p);
        return;
    }
    if (!@hasDecl(N, "el_kind")) @compileError("zevui.el: '" ++ @typeName(N) ++ "' is not an element (use el.div/text/textf/button/icon/when/each)");
    const t = cx.t;
    switch (N.el_kind) {
        .div => {
            var o = openBox(cx, node.sx, p, node.k);
            defer o.end();
            renderChildren(cx, node.children, &o);
        },
        .text, .textf => {
            var o = baseOpts(t, node.sx, p);
            o.id_extra = cx.nextId();
            if (o.color_text == null) o.color_text = ui.dc(t, t.colors.foreground);
            if (N.el_kind == .text)
                dvui.label(@src(), "{s}", .{node.s}, o)
            else
                dvui.label(@src(), N.format, node.args, o);
        },
        .button => {
            const disabled = p.disabled or node.sx.disabled;
            var sx = node.sx;
            if (sx.pad == null) sx = sx.px(3).py(1);
            if (sx.color == null and p.color == null) sx = sx.text(.fg);
            var o = baseOpts(t, sx, p);
            o.id_extra = if (node.k) |k| cx.base +% std.hash.Wyhash.hash(0, k) else cx.nextId();
            if (sx.fill == null) o.background = false;
            if (dvui.button(@src(), node.label, .{}, o) and !disabled) callHandler(cx, node.handler);
        },
        .icon_button => {
            std.debug.assert(std.mem.trim(u8, node.label, " ").len > 0); // a11y: label required
            const c = if (node.sx.color) |cc| sxm.resolvePaint(t, cc) else (p.color orelse t.colors.foreground);
            if (ui.iconButton(@src(), t, cx.nextId(), node.id, node.label, c, p.dir == .row) and !(p.disabled or node.sx.disabled))
                callHandler(cx, node.handler);
        },
        .icon => {
            const c = if (node.color) |r| sxm.resolveRole(t, r) else (p.color orelse t.colors.foreground);
            ui.icon(@src(), t, cx.nextId(), node.id, node.size, c, p.dir == .row);
        },
        .when => if (node.on) renderNode(cx, node.node, p),
        .each => for (node.items, 0..) |item, i| renderNode(cx, N.build(item, i), p),
        .spacer => {
            var o: ui.Opt = .{};
            o.id_extra = cx.nextId();
            o.expand = if (p.dir == .row) .horizontal else .vertical;
            o.border = .all(0);
            var b = dvui.box(@src(), .{}, o);
            b.deinit();
        },
        else => @compileError("zevui.el: unknown element kind"),
    }
}

fn renderChildren(cx: anytype, children: anytype, o: *Open) void {
    const C = @TypeOf(children);
    if (@typeInfo(C) == .@"struct" and @typeInfo(C).@"struct".is_tuple) {
        inline for (children) |child| renderChild(cx, child, o);
    } else renderChild(cx, children, o);
}
fn renderChild(cx: anytype, child: anytype, o: *Open) void {
    const C = @TypeOf(child);
    if (C == @TypeOf(null) or C == void) return;
    if (@typeInfo(C) == .optional) {
        if (child) |c| renderChild(cx, c, o);
        return;
    }
    if (comptime !isString(C) and @hasDecl(C, "el_kind")) {
        switch (C.el_kind) {
            .when => {
                if (child.on) renderChild(cx, child.node, o);
                return;
            },
            .each => {
                for (child.items, 0..) |item, i| renderChild(cx, C.build(item, i), o);
                return;
            },
            else => {},
        }
    }
    o.beforeChild();
    renderNode(cx, child, o.parent);
}
