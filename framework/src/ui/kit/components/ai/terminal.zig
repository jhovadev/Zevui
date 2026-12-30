//! Terminal — read-only output viewer (no command execution): ring buffer of lines,
//! ANSI SGR color parsing into styled spans, CR overwrite (progress bars), auto-scroll.
const std = @import("std");
const Scroll = @import("../../primitives/scroll.zig").Scroll;

pub const AnsiColor = enum(u8) { default = 255, black = 0, red, green, yellow, blue, magenta, cyan, white, bright_black, bright_red, bright_green, bright_yellow, bright_blue, bright_magenta, bright_cyan, bright_white };
pub const Style = struct { fg: AnsiColor = .default, bold: bool = false, dim: bool = false, underline: bool = false };
pub const Span = struct { start: u32, end: u32, style: Style };

/// Parses SGR sequences in `line`; writes visible text to `text_out` and spans to `spans`.
pub fn parseAnsi(line: []const u8, start_style: Style, text_out: []u8, spans: []Span) struct { text: []const u8, spans: []Span, end_style: Style } {
    var st = start_style;
    var w: usize = 0;
    var ns: usize = 0;
    var seg_start: usize = 0;
    var i: usize = 0;
    while (i < line.len) {
        if (line[i] == 0x1b and i + 1 < line.len and line[i + 1] == '[') {
            const end = std.mem.indexOfAnyPos(u8, line, i + 2, "ABCDEFGHJKSTfmnsulh") orelse line.len - 1;
            if (line[end] == 'm') {
                if (w > seg_start and ns < spans.len) {
                    spans[ns] = .{ .start = @intCast(seg_start), .end = @intCast(w), .style = st };
                    ns += 1;
                }
                seg_start = w;
                var params = std.mem.splitScalar(u8, line[i + 2 .. end], ';');
                while (params.next()) |p| {
                    const v = std.fmt.parseInt(u8, p, 10) catch 0;
                    switch (v) {
                        0 => st = .{},
                        1 => st.bold = true,
                        2 => st.dim = true,
                        4 => st.underline = true,
                        22 => {
                            st.bold = false;
                            st.dim = false;
                        },
                        30...37 => st.fg = @fromBackingInt(@intCast(v - 30)),
                        39 => st.fg = .default,
                        90...97 => st.fg = @fromBackingInt(@intCast(v - 90 + 8)),
                        else => {},
                    }
                }
            }
            i = end + 1; // non-SGR CSI sequences are dropped
            continue;
        }
        if (w < text_out.len) {
            text_out[w] = line[i];
            w += 1;
        }
        i += 1;
    }
    if (w > seg_start and ns < spans.len) {
        spans[ns] = .{ .start = @intCast(seg_start), .end = @intCast(w), .style = st };
        ns += 1;
    }
    return .{ .text = text_out[0..w], .spans = spans[0..ns], .end_style = st };
}

/// Fixed-memory scrollback: `max_lines` lines × `line_cap` bytes. Oldest lines drop.
pub fn Buffer(comptime max_lines: usize, comptime line_cap: usize) type {
    return struct {
        const Self = @This();
        lines: [max_lines][line_cap]u8 = undefined,
        lens: [max_lines]u16 = @splat(0),
        head: usize = 0, // index of oldest
        count: usize = 0,
        partial: bool = false, // last line still open (no trailing \n yet)
        scroll: Scroll = .{ .stick_to_bottom = true },
        dropped: u64 = 0,

        fn lastIdx(b: *const Self) usize {
            return (b.head + b.count - 1) % max_lines;
        }
        fn newLine(b: *Self) void {
            if (b.count == max_lines) {
                b.head = (b.head + 1) % max_lines;
                b.dropped += 1;
            } else b.count += 1;
            b.lens[b.lastIdx()] = 0;
        }
        /// Appends raw output. `\r` rewinds the current line (progress bars).
        pub fn write(b: *Self, data: []const u8) void {
            for (data) |c| {
                if (!b.partial) {
                    b.newLine();
                    b.partial = true;
                }
                const li = b.lastIdx();
                switch (c) {
                    '\n' => b.partial = false,
                    '\r' => b.lens[li] = 0,
                    else => if (b.lens[li] < line_cap) {
                        b.lines[li][b.lens[li]] = c;
                        b.lens[li] += 1;
                    },
                }
            }
        }
        pub fn line(b: *const Self, i: usize) []const u8 {
            const k = (b.head + i) % max_lines;
            return b.lines[k][0..b.lens[k]];
        }
        pub fn clear(b: *Self) void {
            b.count = 0;
            b.head = 0;
            b.partial = false;
        }
    };
}

test "ansi spans" {
    var tb: [64]u8 = undefined;
    var sb: [8]Span = undefined;
    const r = parseAnsi("\x1b[1;32mPASS\x1b[0m 12 tests \x1b[2K", .{}, &tb, &sb);
    try std.testing.expectEqualStrings("PASS 12 tests ", r.text);
    try std.testing.expectEqual(AnsiColor.green, r.spans[0].style.fg);
    try std.testing.expect(r.spans[0].style.bold and !r.spans[1].style.bold);
}

test "ring buffer and carriage return" {
    var b = Buffer(3, 32){};
    b.write("building 10%\rbuilding 100%\nok\n");
    try std.testing.expectEqualStrings("building 100%", b.line(0));
    b.write("a\nb\nc");
    try std.testing.expectEqual(@as(usize, 3), b.count);
    try std.testing.expectEqualStrings("a", b.line(0));
    try std.testing.expectEqualStrings("c", b.line(2));
    try std.testing.expectEqual(@as(u64, 2), b.dropped);
}
