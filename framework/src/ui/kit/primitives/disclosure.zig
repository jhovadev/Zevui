//! Open/closed state with an animated progress value (Collapsible, Accordion item, Reasoning…).
const std = @import("std");
const Tween = @import("../core/motion.zig").Tween;

pub const Disclosure = struct {
    open: bool = false,
    anim: Tween = .{},

    pub fn init(open: bool) Disclosure {
        var d = Disclosure{ .open = open };
        d.anim.snap(if (open) 1 else 0);
        return d;
    }
    pub fn set(d: *Disclosure, open: bool) bool {
        if (d.open == open) return false;
        d.open = open;
        d.anim.retarget(if (open) 1 else 0);
        return true;
    }
    pub fn toggle(d: *Disclosure) void {
        _ = d.set(!d.open);
    }
    pub fn advance(d: *Disclosure, dt_us: u64) void {
        d.anim.advance(dt_us);
    }
    /// 0..1 — adapters multiply content height by this to animate expansion.
    pub fn progress(d: Disclosure) f32 {
        return d.anim.value();
    }
    /// Content must still be drawn while closing.
    pub fn visible(d: Disclosure) bool {
        return d.open or d.anim.animating();
    }
};

test "disclosure animates and stays visible while closing" {
    var d = Disclosure.init(true);
    try std.testing.expect(d.set(false));
    try std.testing.expect(d.visible());
    d.advance(1_000_000);
    try std.testing.expect(!d.visible());
    try std.testing.expect(!d.set(false));
}
