//! Flat pre-order tree with expansion state (File Tree, Sidebar groups, nested menus).
//! Nodes are caller-owned; expansion uses an explicit-allocator bitset.
const std = @import("std");
const Allocator = std.mem.Allocator;

pub const Node = struct {
    label: []const u8,
    depth: u16,
    /// True if the node can contain children (folders), even when empty.
    branch: bool = false,
    disabled: bool = false,
};

pub const Tree = struct {
    nodes: []const Node,
    expanded: std.DynamicBitSetUnmanaged,
    focus: ?usize = null,

    pub fn init(gpa: Allocator, nodes: []const Node) Allocator.Error!Tree {
        if (std.debug.runtime_safety) validate(nodes) catch unreachable;
        return .{ .nodes = nodes, .expanded = try .initEmpty(gpa, nodes.len) };
    }
    pub fn deinit(t: *Tree, gpa: Allocator) void {
        t.expanded.deinit(gpa);
    }
    /// Pre-order invariant: depth increases by at most 1 per step; children follow a branch.
    pub fn validate(nodes: []const Node) error{InvalidTree}!void {
        var prev: u16 = 0;
        for (nodes, 0..) |n, i| {
            if (i == 0 and n.depth != 0) return error.InvalidTree;
            if (i > 0 and n.depth > prev + 1) return error.InvalidTree;
            if (i > 0 and n.depth == prev + 1 and !nodes[i - 1].branch) return error.InvalidTree;
            prev = n.depth;
        }
    }
    pub fn isExpanded(t: Tree, i: usize) bool {
        return t.expanded.isSet(i);
    }
    pub fn setExpanded(t: *Tree, i: usize, v: bool) void {
        if (t.nodes[i].branch) t.expanded.setValue(i, v);
    }
    pub fn toggle(t: *Tree, i: usize) void {
        t.setExpanded(i, !t.isExpanded(i));
    }
    pub fn subtreeEnd(t: Tree, i: usize) usize {
        var j = i + 1;
        while (j < t.nodes.len and t.nodes[j].depth > t.nodes[i].depth) j += 1;
        return j;
    }
    pub fn parent(t: Tree, i: usize) ?usize {
        if (t.nodes[i].depth == 0) return null;
        var j = i;
        while (j > 0) {
            j -= 1;
            if (t.nodes[j].depth < t.nodes[i].depth) return j;
        }
        return null;
    }
    /// Iterates visible rows only (collapsed subtrees are skipped in O(1) amortized).
    pub const VisibleIterator = struct {
        t: *const Tree,
        i: usize = 0,
        pub fn next(it: *VisibleIterator) ?usize {
            if (it.i >= it.t.nodes.len) return null;
            const cur = it.i;
            it.i = if (it.t.nodes[cur].branch and !it.t.isExpanded(cur)) it.t.subtreeEnd(cur) else cur + 1;
            return cur;
        }
    };
    pub fn visible(t: *const Tree) VisibleIterator {
        return .{ .t = t };
    }
    pub fn visibleCount(t: *const Tree) usize {
        var it = t.visible();
        var n: usize = 0;
        while (it.next()) |_| n += 1;
        return n;
    }
    pub fn expandAll(t: *Tree, v: bool) void {
        for (t.nodes, 0..) |n, i| if (n.branch) t.expanded.setValue(i, v);
    }
    pub const Key = enum { up, down, left, right, home, end, activate };
    /// WAI-ARIA tree keyboard model.
    pub fn key(t: *Tree, k: Key) void {
        const f = t.focus orelse {
            t.focus = if (t.nodes.len > 0) 0 else null;
            return;
        };
        switch (k) {
            .down, .up, .home, .end => {
                var prev: ?usize = null;
                var it = t.visible();
                var first: ?usize = null;
                var last: usize = 0;
                var found = false;
                while (it.next()) |v| {
                    if (first == null) first = v;
                    if (found and k == .down) {
                        t.focus = v;
                        return;
                    }
                    if (v == f) {
                        found = true;
                        if (k == .up) {
                            if (prev) |p| t.focus = p;
                        }
                    }
                    prev = v;
                    last = v;
                }
                if (k == .home) t.focus = first;
                if (k == .end) t.focus = last;
            },
            .right => if (t.nodes[f].branch) {
                if (!t.isExpanded(f)) t.setExpanded(f, true) else if (f + 1 < t.nodes.len and t.nodes[f + 1].depth > t.nodes[f].depth) {
                    t.focus = f + 1;
                }
            },
            .left => if (t.nodes[f].branch and t.isExpanded(f)) t.setExpanded(f, false) else if (t.parent(f)) |p| {
                t.focus = p;
            },
            .activate => t.toggle(f),
        }
    }
};

test "visible rows and keyboard" {
    const gpa = std.testing.allocator;
    const nodes = [_]Node{
        .{ .label = "src", .depth = 0, .branch = true },
        .{ .label = "ui", .depth = 1, .branch = true },
        .{ .label = "button.zig", .depth = 2 },
        .{ .label = "root.zig", .depth = 1 },
        .{ .label = "README.md", .depth = 0 },
    };
    var t = try Tree.init(gpa, &nodes);
    defer t.deinit(gpa);
    try std.testing.expectEqual(@as(usize, 2), t.visibleCount());
    t.key(.home);
    t.key(.right); // expand src
    try std.testing.expectEqual(@as(usize, 4), t.visibleCount());
    t.key(.right); // move into ui
    try std.testing.expectEqual(@as(?usize, 1), t.focus);
    t.key(.down); // ui collapsed → root.zig
    try std.testing.expectEqual(@as(?usize, 3), t.focus);
    t.key(.left); // parent
    try std.testing.expectEqual(@as(?usize, 0), t.focus);
    t.key(.end);
    try std.testing.expectEqual(@as(?usize, 4), t.focus);
    try std.testing.expectError(error.InvalidTree, Tree.validate(&[_]Node{ .{ .label = "a", .depth = 0 }, .{ .label = "b", .depth = 1 } }));
}
