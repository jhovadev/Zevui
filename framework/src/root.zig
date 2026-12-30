//! Public Zevui runtime API (Zig 0.17.1).
//! No CSV parser, ZData, Initializr or application-specific identity here.

pub const config = @import("config.zig");
pub const storage = @import("storage.zig");

/// UI primitives are reusable with or without the CSV Explorer.
/// `tokens` and `hooks` have no DVUI dependency; adapters render via DVUI.
pub const ui = struct {
    pub const tokens = @import("ui/tokens.zig");
    pub const hooks = @import("ui/hooks.zig");
    pub const style = @import("ui/dvui_style.zig");
    pub const components = @import("ui/components.zig");
    pub const icons = @import("ui/icons.zig");
    pub const heatmap = @import("ui/heatmap.zig");
    pub const heatmap_model = @import("ui/heatmap_model.zig");
    pub const progress = @import("ui/progress.zig");
    pub const calendar_model = @import("ui/calendar_model.zig");
    pub const calendar = @import("ui/calendar.zig");
    pub const input = @import("ui/input.zig");
    pub const checkbox_field = @import("ui/checkbox_field.zig");
    pub const separator = @import("ui/separator.zig");
    /// Native shadcn-inspired kit: 86 pure-Zig component models (no DVUI import).
    pub const kit = @import("ui/kit/kit.zig");
    /// Maps the existing Appearance (mode/accent/density) to kit semantic tokens.
    pub const kit_bridge = @import("ui/kit/core/zevui_bridge.zig");
    /// DVUI adapters for the kit. Importing them requires the consumer's `dvui` module.
    pub const kit_dvui = @import("ui/kit/dvui/root.zig");
};

const kit_options = @import("zevui_kit_options");

/// Optional adapters, compiled only when their build flag is on
/// (`-Denable_zstack`, `-Denable_zlucide`; both default to true).
pub const adapters = struct {
    pub const zstack = if (kit_options.enable_zstack) @import("ui/kit/adapters/zstack/root.zig") else struct {};
    pub const zlucide = if (kit_options.enable_zlucide) @import("ui/kit/adapters/zlucide/root.zig") else struct {};
    pub const zlucide_browser = if (kit_options.enable_zlucide) @import("ui/kit/adapters/zlucide/browser.zig") else struct {};
};
pub const features = struct {
    pub const zstack = kit_options.enable_zstack;
    pub const zlucide = kit_options.enable_zlucide;
    pub const zstack_data = kit_options.enable_zstack_data;
};

/// Icon provider for `Tokens.icons`: ZLucide TinyVG when linked, Latin-1 fallbacks otherwise.
pub fn iconProvider() ui.kit.icon.Provider {
    return if (kit_options.enable_zlucide) adapters.zlucide.provider else ui.kit.icon.Provider.none;
}
