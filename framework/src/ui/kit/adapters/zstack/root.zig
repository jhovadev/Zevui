//! ZStack adapter layer: headless engines bridged to ZevUI ports. Imported only when
//! the build enables `-Denable_zstack` (default). ZStack never imports ZevUI or DVUI.
pub const runtime = @import("runtime.zig");
pub const UiRuntime = runtime.UiRuntime;
pub const pacer = @import("pacer.zig");
pub const hotkeys = @import("hotkeys.zig");
pub const form = @import("form.zig");
pub const FormAdapter = form.FormAdapter;
pub const virtual_list = @import("virtual_list.zig");
pub const VirtualList = virtual_list.VirtualList;
pub const data_table = @import("data_table.zig");
pub const DataTable = data_table.DataTable;
pub const charts = @import("charts.zig");
pub const ChartView = charts.ChartView;
pub const data_binding = @import("data_binding.zig");

/// Re-exported engines for apps that need the raw APIs.
pub const engines = struct {
    pub const foundation = @import("zstack_foundation");
    pub const store = @import("zstack_store");
    pub const hotkeys = @import("zstack_hotkeys");
    pub const form = @import("zstack_form");
    pub const virtual = @import("zstack_virtual");
    pub const table = @import("zstack_table");
    pub const charts = @import("zstack_charts");
};
