//! GPUI's "make it interactive" counter, written with ZevUI `el`.
const zevui = @import("zevui");
const el = zevui.ui.kit_dvui.el;
const cls = el.cls;

pub const Counter = struct {
    count: i32 = 0,
    history: [8]i32 = @splat(0),
    len: usize = 0,

    fn push(self: *Counter) void {
        if (self.len == self.history.len) {
            @memmove(self.history[0 .. self.len - 1], self.history[1..self.len]);
            self.len -= 1;
        }
        self.history[self.len] = self.count;
        self.len += 1;
    }
    pub fn dec(self: *Counter, cx: *el.Cx(Counter)) void {
        self.count -= 1;
        self.push();
        cx.notify();
    }
    pub fn inc(self: *Counter, cx: *el.Cx(Counter)) void {
        self.count += 1;
        self.push();
        cx.notify();
    }
    pub fn reset(self: *Counter, cx: *el.Cx(Counter)) void {
        self.* = .{};
        cx.notify();
    }

    const btn = cls("px-4 py-2 bg-secondary hover:bg-muted rounded-md text-secondary-foreground");

    fn chip(v: i32, i: usize) el.Textf("{d}", struct { i32 }) {
        _ = i;
        return el.textf("{d}", .{v}).style(cls("text-muted-foreground"));
    }

    pub fn render(self: *Counter, cx: *el.Cx(Counter)) void {
        cx.render(el.div(cls("flex flex-col gap-4 size-full items-center justify-center bg-canvas p-6"), .{
            el.textf("{d}", .{self.count}).style(cls("text-3xl text-foreground")),
            el.div(cls("flex gap-2"), .{
                el.button("-", btn, Counter.dec).key("decrement"),
                el.button("+", btn, Counter.inc).key("increment"),
                el.when(self.count != 0, el.button("Reset", cls("px-3 py-2 rounded-md text-destructive hover:bg-muted"), Counter.reset).key("reset")),
            }),
            el.when(self.len > 0, el.div(cls("flex gap-2 items-center"), .{
                el.text("History").style(cls("text-sm text-muted-foreground")),
                el.each(i32, self.history[0..self.len], chip),
            })),
        }));
    }
};
