//! Scoped keyboard engine on top of zstack-hotkeys, plus Latin-1 keycap formatting for `kbd`.
const std = @import("std");
const hk = @import("zstack_hotkeys");

pub const Platform = hk.Platform;
pub const KeyEvent = hk.KeyEvent;

/// Scope ladder used by the kit. `modal` and `menu` are exclusive: while active, global
/// shortcuts are blocked so Esc/arrows unwind the topmost layer only.
pub const Scope = enum { global, modal, menu, table, editor };

pub const Callback = hk.manager.Callback;

pub const KeyboardEngine = struct {
    mgr: hk.HotkeyManager,
    ids: [std.enums.values(Scope).len]hk.scope.ScopeId = @splat(0),
    stack: [16]hk.scope.ScopeManager.Handle = undefined,
    depth: usize = 0,

    /// In-place init (the manager is large: 256 fixed registrations, no allocation).
    pub fn init(self: *KeyboardEngine, platform: Platform) !void {
        self.* = .{ .mgr = hk.HotkeyManager.init(platform) };
        for (std.enums.values(Scope)) |s| {
            self.ids[@backingInt(s)] = if (s == .global) hk.scope.global else try self.mgr.scopes.define(@tagName(s));
        }
    }
    pub fn scopeId(self: *const KeyboardEngine, s: Scope) hk.scope.ScopeId {
        return self.ids[@backingInt(s)];
    }
    /// `binding` uses zstack syntax: "Mod+K", "g g", "Shift+?", "Escape".
    pub fn bind(self: *KeyboardEngine, binding: []const u8, s: Scope, cb: Callback) !u32 {
        return self.mgr.register(binding, .{ .scope = self.scopeId(s), .ignore_inputs = if (s == .editor) .never else .auto }, cb);
    }
    pub fn unbind(self: *KeyboardEngine, id: u32) void {
        self.mgr.unregister(id);
    }
    /// Push a layer (dialog, menu, table focus, editor). Overlays are exclusive.
    pub fn push(self: *KeyboardEngine, s: Scope) !void {
        if (self.depth == self.stack.len) return error.ScopeStackOverflow;
        const parent = if (self.depth == 0) hk.scope.global else self.stack[self.depth - 1].id;
        self.stack[self.depth] = self.mgr.scopes.activate(self.scopeId(s), .{ .parent = parent, .exclusive = s == .modal or s == .menu }, self.mgr.currentEventSeq());
        self.depth += 1;
    }
    /// Pops the topmost layer (Esc unwinding). Returns false when only global remains.
    pub fn pop(self: *KeyboardEngine) bool {
        if (self.depth == 0) return false;
        self.depth -= 1;
        self.mgr.scopes.release(self.stack[self.depth]);
        return true;
    }
    pub fn top(self: *const KeyboardEngine) Scope {
        if (self.depth == 0) return .global;
        const id = self.stack[self.depth - 1].id;
        for (std.enums.values(Scope)) |s| if (self.scopeId(s) == id) return s;
        return .global;
    }
    pub fn handle(self: *KeyboardEngine, ev: KeyEvent) hk.manager.Result {
        return self.mgr.handle(ev);
    }
};

/// Platform-aware keycap text restricted to Latin-1 (DVUI's default font has no U+2318).
pub fn label(binding: []const u8, platform: Platform, out: []u8) ![]const u8 {
    const h = try hk.parse(binding, platform);
    var w: std.Io.Writer = .fixed(out);
    for (h.slice(), 0..) |c, i| {
        if (i > 0) try w.writeByte(' ');
        const m = c.modifiers;
        if (platform == .macos) {
            if (m.ctrl) try w.writeAll("Ctrl+");
            if (m.alt) try w.writeAll("Opt+");
            if (m.shift) try w.writeAll("Shift+");
            if (m.meta) try w.writeAll("Cmd+");
        } else {
            if (m.ctrl) try w.writeAll("Ctrl+");
            if (m.alt) try w.writeAll("Alt+");
            if (m.alt_graph) try w.writeAll("AltGr+");
            if (m.shift) try w.writeAll("Shift+");
            if (m.meta) try w.writeAll(if (platform == .windows) "Win+" else "Super+");
        }
        if (std.mem.eql(u8, c.key, " ")) {
            try w.writeAll("Space");
        } else if (c.key.len == 1 and std.ascii.isAlphabetic(c.key[0])) {
            try w.writeByte(std.ascii.toUpper(c.key[0]));
        } else if (std.mem.eql(u8, c.key, "Escape")) {
            try w.writeAll("Esc");
        } else try w.writeAll(c.key);
    }
    return w.buffered();
}

/// Splits a formatted label into individual keycaps for the `kbd` component.
pub fn keycaps(text: []const u8, out: [][]const u8) [][]const u8 {
    var n: usize = 0;
    var steps = std.mem.tokenizeScalar(u8, text, ' ');
    while (steps.next()) |step| {
        var parts = std.mem.splitScalar(u8, step, '+');
        while (parts.next()) |p| {
            if (n == out.len) return out[0..n];
            out[n] = if (p.len == 0) "+" else p;
            n += 1;
        }
    }
    return out[0..n];
}

/// Host-neutral key input (fill from DVUI/SDL key events in the app shell).
pub const KeyInput = struct {
    key: []const u8,
    code: []const u8 = "",
    ctrl: bool = false,
    alt: bool = false,
    shift: bool = false,
    meta: bool = false,
    repeat: bool = false,
    in_text_input: bool = false,
    timestamp_ms: i64 = 0,

    pub fn event(k: KeyInput) KeyEvent {
        return .{ .key = k.key, .code = k.code, .modifiers = .{ .ctrl = k.ctrl, .alt = k.alt, .shift = k.shift, .meta = k.meta }, .repeat = k.repeat, .timestamp_ms = k.timestamp_ms, .target_kind = if (k.in_text_input) .text_input else .document };
    }
};

const tt = std.testing;

const Counter = struct {
    hits: [8]u32 = @splat(0),
    fn cb(ctx: ?*anyopaque, id: u32, _: KeyEvent) void {
        const self: *Counter = @ptrCast(@alignCast(ctx.?));
        self.hits[id] += 1;
    }
};

test "Mod+K opens the palette; modal scope blocks global shortcuts until Esc unwinds" {
    var eng: KeyboardEngine = undefined;
    try eng.init(.windows);
    var c: Counter = .{};
    const palette = try eng.bind("Mod+K", .global, .{ .ctx = &c, .f = Counter.cb });
    const close = try eng.bind("Escape", .modal, .{ .ctx = &c, .f = Counter.cb });
    _ = eng.handle((KeyInput{ .key = "k", .code = "KeyK", .ctrl = true }).event());
    try tt.expectEqual(@as(u32, 1), c.hits[palette]);
    try eng.push(.modal);
    try tt.expectEqual(Scope.modal, eng.top());
    const r = eng.handle((KeyInput{ .key = "k", .code = "KeyK", .ctrl = true }).event());
    try tt.expect(r.fired == null);
    _ = eng.handle((KeyInput{ .key = "Escape", .code = "Escape" }).event());
    try tt.expectEqual(@as(u32, 1), c.hits[close]);
    try tt.expect(eng.pop());
    try tt.expect(!eng.pop());
    _ = eng.handle((KeyInput{ .key = "k", .code = "KeyK", .ctrl = true }).event());
    try tt.expectEqual(@as(u32, 2), c.hits[palette]);
}

test "sequences (g g) fire once and plain letters are ignored inside text inputs" {
    var eng: KeyboardEngine = undefined;
    try eng.init(.linux);
    var c: Counter = .{};
    const top_id = try eng.bind("g g", .table, .{ .ctx = &c, .f = Counter.cb });
    try eng.push(.table);
    _ = eng.handle((KeyInput{ .key = "g", .code = "KeyG", .timestamp_ms = 0 }).event());
    _ = eng.handle((KeyInput{ .key = "g", .code = "KeyG", .timestamp_ms = 100 }).event());
    try tt.expectEqual(@as(u32, 1), c.hits[top_id]);
    _ = eng.handle((KeyInput{ .key = "g", .code = "KeyG", .in_text_input = true, .timestamp_ms = 200 }).event());
    _ = eng.handle((KeyInput{ .key = "g", .code = "KeyG", .in_text_input = true, .timestamp_ms = 300 }).event());
    try tt.expectEqual(@as(u32, 1), c.hits[top_id]);
}

test "keycap labels are platform-aware and Latin-1" {
    var b: [64]u8 = undefined;
    try tt.expectEqualStrings("Cmd+K", try label("Mod+K", .macos, &b));
    try tt.expectEqualStrings("Ctrl+K", try label("Mod+K", .windows, &b));
    try tt.expectEqualStrings("Ctrl+Shift+P", try label("Mod+Shift+P", .linux, &b));
    try tt.expectEqualStrings("G G", try label("g g", .linux, &b));
    try tt.expectEqualStrings("Esc", try label("Escape", .linux, &b));
    var caps: [8][]const u8 = undefined;
    const k = keycaps("Ctrl+Shift+P", &caps);
    try tt.expectEqual(@as(usize, 3), k.len);
    try tt.expectEqualStrings("P", k[2]);
}
