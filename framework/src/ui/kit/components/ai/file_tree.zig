//! File Tree — hierarchical file browser over the Tree primitive: icons by file kind,
//! selection, expand-to-path, change markers (added/modified/deleted).
const std = @import("std");
const Allocator = std.mem.Allocator;
const tree = @import("../../primitives/tree.zig");
const attachment = @import("../data_display/attachment.zig");

pub const Change = enum { none, added, modified, deleted };

pub const FileTree = struct {
    t: tree.Tree,
    changes: []const Change = &.{},
    selected: ?usize = null,

    pub fn init(gpa: Allocator, nodes: []const tree.Node) !FileTree {
        return .{ .t = try tree.Tree.init(gpa, nodes) };
    }
    pub fn deinit(f: *FileTree, gpa: Allocator) void {
        f.t.deinit(gpa);
    }
    pub fn icon(f: FileTree, i: usize) []const u8 {
        const n = f.t.nodes[i];
        if (n.branch) return if (f.t.isExpanded(i)) "folder-open" else "folder";
        return switch ((attachment.Attachment{ .name = n.label }).kind()) {
            .code => "file-code",
            .image => "file-image",
            .spreadsheet => "file-spreadsheet",
            .archive => "file-archive",
            .text, .document => "file-text",
            else => "file",
        };
    }
    /// Activating a file selects it; activating a folder toggles it.
    pub fn activate(f: *FileTree, i: usize) ?usize {
        f.t.focus = i;
        if (f.t.nodes[i].branch) {
            f.t.toggle(i);
            return null;
        }
        f.selected = i;
        return i;
    }
    /// Expands all ancestors of `i` (reveal in tree).
    pub fn reveal(f: *FileTree, i: usize) void {
        var p = f.t.parent(i);
        while (p) |x| : (p = f.t.parent(x)) f.t.setExpanded(x, true);
        f.t.focus = i;
    }
    /// Folder shows a dot if any descendant changed.
    pub fn folderChanged(f: FileTree, i: usize) bool {
        if (f.changes.len == 0) return false;
        for (i + 1..f.t.subtreeEnd(i)) |j| if (j < f.changes.len and f.changes[j] != .none) return true;
        return false;
    }
};

test "file tree" {
    const gpa = std.testing.allocator;
    const nodes = [_]tree.Node{
        .{ .label = "framework", .depth = 0, .branch = true },
        .{ .label = "src", .depth = 1, .branch = true },
        .{ .label = "root.zig", .depth = 2 },
        .{ .label = "README.md", .depth = 0 },
    };
    var f = try FileTree.init(gpa, &nodes);
    defer f.deinit(gpa);
    f.changes = &.{ .none, .none, .modified, .none };
    f.reveal(2);
    try std.testing.expectEqual(@as(usize, 4), f.t.visibleCount());
    try std.testing.expectEqualStrings("file-code", f.icon(2));
    try std.testing.expectEqualStrings("folder-open", f.icon(0));
    try std.testing.expect(f.folderChanged(0));
    try std.testing.expectEqual(@as(?usize, 2), f.activate(2));
}
