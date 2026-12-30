//! Single test root for the dependency-free core: one compile of std instead of eight.
test {
    _ = @import("config.zig");
    _ = @import("ui/tokens.zig");
    _ = @import("ui/hooks.zig");
    _ = @import("ui/heatmap_model.zig");
    _ = @import("ui/calendar_model.zig");
    _ = @import("storage.zig");
    _ = @import("ui/kit/core/sx.zig");
    _ = @import("ui/kit_test.zig");
}
