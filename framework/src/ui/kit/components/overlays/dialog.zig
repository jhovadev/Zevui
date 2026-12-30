//! Dialog — modal window: overlay, centered content with max width, header/body/footer
//! composition, Escape/outside/close-button dismissal, focus trap, enter/exit animation.
const std = @import("std");
const modal = @import("../../primitives/modal.zig");
const g = @import("../../core/geometry.zig");
const Tokens = @import("../../core/tokens.zig").Tokens;

pub const Size = enum { sm, default, lg, xl, full };
pub const Options = struct { size: Size = .default, show_close: bool = true, policy: modal.Policy = .{} };

pub const State = struct {
    m: modal.Modal = .{},
    pub fn open(s: *State) void {
        s.m.show();
    }
    pub fn close(s: *State, why: modal.CloseReason) bool {
        return s.m.requestClose(why);
    }
    pub fn isOpen(s: State) bool {
        return s.m.isOpen();
    }
    pub fn visible(s: State) bool {
        return s.m.vis.visible();
    }
    pub fn advance(s: *State, dt_us: u64) void {
        s.m.vis.advance(dt_us);
    }
};

pub fn maxWidth(sz: Size) f32 {
    return switch (sz) {
        .sm => 384,
        .default => 512,
        .lg => 672,
        .xl => 896,
        .full => std.math.inf(f32),
    };
}

pub const Frame = struct { content: g.Rect, overlay_alpha: f32, scale: f32 };
/// Content rect centered in the window (height from content), with zoom/fade progress.
pub fn frame(t: *const Tokens, window: g.Rect, content_h: f32, o: Options, s: State) Frame {
    const margin = t.spacing.at(4);
    const w = @min(maxWidth(o.size), window.w - 2 * margin);
    const h = @min(content_h, window.h - 2 * margin);
    const p = s.m.vis.progress();
    return .{
        .content = .{ .x = window.x + (window.w - w) / 2, .y = window.y + (window.h - h) / 2, .w = w, .h = h },
        .overlay_alpha = p,
        .scale = 0.95 + 0.05 * p,
    };
}

test "dialog lifecycle and frame" {
    const t = Tokens.resolve(.{});
    var s = State{};
    s.open();
    s.advance(1_000_000);
    const f = frame(&t, .{ .w = 1000, .h = 700 }, 300, .{}, s);
    try std.testing.expectEqual(@as(f32, 244), f.content.x);
    try std.testing.expectEqual(@as(f32, 1), f.scale);
    try std.testing.expect(s.close(.outside));
    try std.testing.expect(s.visible()); // exit animation still running
    const narrow = frame(&t, .{ .w = 300, .h = 700 }, 300, .{}, s);
    try std.testing.expectEqual(@as(f32, 300 - 32), narrow.content.w);
}
