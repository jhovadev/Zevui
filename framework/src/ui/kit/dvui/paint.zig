//! F10 color helpers kept for existing callers; now honor `Paint.opacity` via the adapter kernel.
const dvui = @import("dvui");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const style = @import("../core/style.zig");
const ui = @import("ui.zig");

pub fn flat(t: *const Tokens, c: Color) Color {
    return ui.flat(t, c);
}
pub fn col(t: *const Tokens, c: Color) dvui.ColorOrGradient {
    return ui.dc(t, c);
}
pub fn fill(t: *const Tokens, p: style.Paint) dvui.ColorOrGradient {
    return ui.dc(t, ui.resolve(t, p).fill);
}
pub fn text(t: *const Tokens, p: style.Paint) dvui.ColorOrGradient {
    return ui.dc(t, ui.resolve(t, p).text);
}
pub fn border(t: *const Tokens, p: style.Paint) dvui.ColorOrGradient {
    const r = ui.resolve(t, p);
    return ui.dc(t, r.border orelse r.fill);
}
pub fn corner(r: f32) f32 {
    return @min(r, 12);
}
