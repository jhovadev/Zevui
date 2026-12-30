//! Virtualized lists on zstack-virtual (scroll-area, message-scroller, file-tree,
//! command/combobox results, icon browser rows).
const std = @import("std");
const vz = @import("zstack_virtual");

pub const VirtualItem = vz.VirtualItem;

pub const VirtualList = struct {
    gpa: std.mem.Allocator,
    virt: vz.Virtualizer,
    items: std.ArrayList(vz.VirtualItem) = .empty,

    pub fn init(gpa: std.mem.Allocator, count: usize, row_h: f32, overscan: usize) VirtualList {
        return .{ .gpa = gpa, .virt = vz.Virtualizer.init(gpa, .{ .count = count, .estimate_size = row_h, .overscan = overscan }) };
    }
    pub fn deinit(self: *VirtualList) void {
        self.virt.deinit();
        self.items.deinit(self.gpa);
    }
    pub fn setCount(self: *VirtualList, n: usize) !void {
        if (n != self.virt.opts.count) try self.virt.setCount(n);
    }
    pub fn setViewport(self: *VirtualList, h: f32) void {
        self.virt.setViewport(h);
    }
    pub fn setScroll(self: *VirtualList, y: f32) void {
        self.virt.setScrollOffset(self.virt.clampOffset(y));
    }
    pub fn totalHeight(self: *const VirtualList) f32 {
        return @floatCast(self.virt.getTotalSize());
    }
    /// Rows to draw this frame (overscan included). Slice is valid until the next call.
    pub fn visible(self: *VirtualList) ![]const vz.VirtualItem {
        try self.virt.getVirtualItems(&self.items);
        return self.items.items;
    }
    /// Keeps keyboard-focused row in view (Arrow/Home/End navigation).
    pub fn ensureVisible(self: *VirtualList, index: usize) void {
        if (self.virt.getOffsetForIndex(index, .auto)) |off| self.virt.setScrollOffset(off);
    }
    pub fn measure(self: *VirtualList, index: usize, h: f32) !void {
        try self.virt.measureElement(index, h);
    }
};

test "100k-row list renders a bounded window and keeps memory flat while scrolling" {
    const harness = @import("zstack_harness");
    var ca = harness.CountingAllocator.init(std.testing.allocator);
    var list = VirtualList.init(ca.allocator(), 100_000, 28, 4);
    defer list.deinit();
    list.setViewport(560);
    _ = try list.visible();
    list.setScroll(28 * 50_000);
    _ = try list.visible();
    const warm = ca.live_bytes;
    var y: f32 = 0;
    while (y < 28 * 99_000) : (y += 28 * 997) {
        list.setScroll(y);
        const rows = try list.visible();
        try std.testing.expect(rows.len <= 20 + 2 * 4 + 1);
    }
    try std.testing.expectEqual(warm, ca.live_bytes);
    list.ensureVisible(99_999);
    const rows = try list.visible();
    try std.testing.expectEqual(@as(usize, 99_999), rows[rows.len - 1].index);
}
