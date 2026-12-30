//! data_binding port: maps any reactive source (zstack-query, zstack-db live query, or a
//! plain slice) onto the kit's async states without coupling widgets to storage.
const std = @import("std");

pub const State = enum { idle, loading, refreshing, empty, ready, failed };

/// Which component renders each state (data-table / skeleton / empty / alert).
pub const Surface = enum { skeleton, data_table, empty, alert };

pub fn surfaceFor(s: State) Surface {
    return switch (s) {
        .idle, .loading => .skeleton,
        .refreshing, .ready => .data_table,
        .empty => .empty,
        .failed => .alert,
    };
}

pub const Snapshot = struct { state: State, rows: usize = 0, error_text: ?[]const u8 = null };

pub const Source = struct {
    ctx: *const anyopaque,
    snapshotFn: *const fn (ctx: *const anyopaque) Snapshot,
    pub fn snapshot(s: Source) Snapshot {
        return s.snapshotFn(s.ctx);
    }
};

/// Generic status mapping shared by the query/db adapters.
pub fn classify(has_data: bool, rows: usize, fetching: bool, failed: bool) State {
    if (failed and !has_data) return .failed;
    if (!has_data) return if (fetching) .loading else .idle;
    if (rows == 0) return if (fetching) .loading else .empty;
    return if (fetching) .refreshing else .ready;
}

/// Static slice source (tests, demos, offline-first caches).
pub fn SliceSource(comptime T: type) type {
    return struct {
        items: ?[]const T = null,
        fetching: bool = false,
        err: ?[]const u8 = null,
        fn snap(ctx: *const anyopaque) Snapshot {
            const self: *const @This() = @ptrCast(@alignCast(ctx));
            const n = if (self.items) |i| i.len else 0;
            return .{ .state = classify(self.items != null, n, self.fetching, self.err != null), .rows = n, .error_text = self.err };
        }
        pub fn source(self: *const @This()) Source {
            return .{ .ctx = self, .snapshotFn = snap };
        }
    };
}

test "binding states map to skeleton/table/empty/alert surfaces" {
    var src: SliceSource(u32) = .{ .fetching = true };
    try std.testing.expectEqual(Surface.skeleton, surfaceFor(src.source().snapshot().state));
    src = .{ .items = &.{} };
    try std.testing.expectEqual(Surface.empty, surfaceFor(src.source().snapshot().state));
    src = .{ .items = &.{ 1, 2, 3 }, .fetching = true };
    try std.testing.expectEqual(State.refreshing, src.source().snapshot().state);
    src = .{ .err = "offline" };
    try std.testing.expectEqual(Surface.alert, surfaceFor(src.source().snapshot().state));
}
