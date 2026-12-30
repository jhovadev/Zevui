//! Attachment — file chip: kind detection, size label, upload progress/error, removal.
const std = @import("std");
const fmt = @import("../../primitives/format.zig");

pub const Kind = enum { image, video, audio, pdf, document, spreadsheet, archive, code, text, other };
pub const Status = union(enum) { ready, uploading: f32, failed: []const u8 };

pub const Attachment = struct {
    name: []const u8,
    size: u64 = 0,
    mime: []const u8 = "",
    status: Status = .ready,

    pub fn kind(a: Attachment) Kind {
        if (std.mem.startsWith(u8, a.mime, "image/")) return .image;
        if (std.mem.startsWith(u8, a.mime, "video/")) return .video;
        if (std.mem.startsWith(u8, a.mime, "audio/")) return .audio;
        const dot = std.mem.lastIndexOfScalar(u8, a.name, '.') orelse return .other;
        const ext = a.name[dot + 1 ..];
        const table = .{
            .{ Kind.image, [_][]const u8{ "png", "jpg", "jpeg", "gif", "webp", "svg", "bmp" } },
            .{ Kind.pdf, [_][]const u8{"pdf"} },
            .{ Kind.document, [_][]const u8{ "doc", "docx", "odt", "rtf", "md" } },
            .{ Kind.spreadsheet, [_][]const u8{ "xls", "xlsx", "csv", "ods", "tsv" } },
            .{ Kind.archive, [_][]const u8{ "zip", "tar", "gz", "7z", "rar" } },
            .{ Kind.code, [_][]const u8{ "zig", "c", "h", "py", "js", "ts", "rs", "kt", "go", "json", "zon", "bat" } },
            .{ Kind.text, [_][]const u8{ "txt", "log" } },
            .{ Kind.audio, [_][]const u8{ "mp3", "wav", "ogg" } },
            .{ Kind.video, [_][]const u8{ "mp4", "mkv", "webm" } },
        };
        inline for (table) |row| for (row[1]) |e| if (std.ascii.eqlIgnoreCase(e, ext)) return row[0];
        return .other;
    }
    pub fn sizeLabel(a: Attachment, buf: []u8) []const u8 {
        return fmt.bytes(a.size, buf);
    }
    pub fn removable(a: Attachment) bool {
        return a.status != .uploading;
    }
};

/// Caller-owned bounded list (e.g. Prompt Input attachments).
pub fn List(comptime cap: usize) type {
    return struct {
        const Self = @This();
        items: [cap]Attachment = undefined,
        len: usize = 0,
        max_bytes: u64 = 25 * 1024 * 1024,
        pub fn add(l: *Self, a: Attachment) error{ TooMany, TooLarge }!void {
            if (l.len == cap) return error.TooMany;
            if (a.size > l.max_bytes) return error.TooLarge;
            l.items[l.len] = a;
            l.len += 1;
        }
        pub fn remove(l: *Self, i: usize) bool {
            if (i >= l.len or !l.items[i].removable()) return false;
            std.mem.copyForwards(Attachment, l.items[i .. l.len - 1], l.items[i + 1 .. l.len]);
            l.len -= 1;
            return true;
        }
        pub fn slice(l: *const Self) []const Attachment {
            return l.items[0..l.len];
        }
    };
}

test "kind, size, list rules" {
    try std.testing.expectEqual(Kind.spreadsheet, (Attachment{ .name = "Report.XLSX" }).kind());
    try std.testing.expectEqual(Kind.image, (Attachment{ .name = "x", .mime = "image/png" }).kind());
    var l = List(2){};
    try l.add(.{ .name = "a.pdf", .size = 10 });
    try l.add(.{ .name = "b.zip", .status = .{ .uploading = 0.4 } });
    try std.testing.expectError(error.TooMany, l.add(.{ .name = "c" }));
    try std.testing.expect(!l.remove(1));
    try std.testing.expect(l.remove(0));
    try std.testing.expectEqualStrings("b.zip", l.slice()[0].name);
}
