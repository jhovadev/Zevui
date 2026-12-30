//! Ports: the only external capabilities component models need. Adapters provide them.
//! Function-pointer structs (no vtables/allocations); `null` means "capability absent".
pub const Clipboard = struct {
    ctx: *anyopaque,
    getFn: *const fn (ctx: *anyopaque, buf: []u8) []const u8,
    setFn: *const fn (ctx: *anyopaque, text: []const u8) bool,
    pub fn get(c: Clipboard, buf: []u8) []const u8 {
        return c.getFn(c.ctx, buf);
    }
    pub fn set(c: Clipboard, text: []const u8) bool {
        return c.setFn(c.ctx, text);
    }
};

/// Monotonic milliseconds supplied by the adapter (e.g. from DVUI frame time).
pub const Millis = u64;
