//! Test root for the native UI kit inside the Zevui SDK (module root = src/ui so the
//! bridge may reach the existing `tokens.zig`).
test {
    _ = @import("kit/kit.zig");
    _ = @import("kit/core/zevui_bridge.zig");
}
