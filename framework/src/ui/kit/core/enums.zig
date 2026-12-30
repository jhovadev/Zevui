//! Zig 0.17 enum reflection helper (std.meta.fields was removed).
pub fn values(comptime E: type) [@typeInfo(E).@"enum".field_values.len]E {
    const vals = @typeInfo(E).@"enum".field_values;
    var out: [vals.len]E = undefined;
    inline for (vals, 0..) |v, i| out[i] = @fromBackingInt(@intCast(v));
    return out;
}
