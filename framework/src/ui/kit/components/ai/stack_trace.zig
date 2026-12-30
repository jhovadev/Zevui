//! Stack Trace — parses Zig, Python, JavaScript/Node and JVM traces into frames
//! (function, file, line, col), flags library/internal frames, collapses them.
const std = @import("std");

pub const Frame = struct { func: []const u8 = "", file: []const u8 = "", line: u32 = 0, col: u32 = 0, internal: bool = false };
pub const Trace = struct { title: []const u8, frames: []Frame };

fn num(s: []const u8) u32 {
    return std.fmt.parseInt(u32, std.mem.trim(u8, s, " )"), 10) catch 0;
}
fn isInternal(file: []const u8) bool {
    const marks = [_][]const u8{ "/lib/std/", "\\lib\\std\\", "node_modules", "node:internal", "site-packages", "/usr/lib/", "java.base/" };
    for (marks) |m| if (std.mem.indexOf(u8, file, m) != null) return true;
    return false;
}
/// "path:line:col" (also handles Windows drive letters "C:\x\y.zig:10:5").
fn splitLoc(loc: []const u8, f: *Frame) bool {
    const last = std.mem.lastIndexOfScalar(u8, loc, ':') orelse return false;
    const prev = std.mem.lastIndexOfScalar(u8, loc[0..last], ':') orelse return false;
    if (prev < 2) return false;
    const l = num(loc[prev + 1 .. last]);
    const c = num(loc[last + 1 ..]);
    if (l == 0) return false;
    f.file = loc[0..prev];
    f.line = l;
    f.col = c;
    return true;
}

pub fn parse(text: []const u8, out: []Frame) Trace {
    var n: usize = 0;
    var title: []const u8 = "";
    var it = std.mem.splitScalar(u8, text, '\n');
    while (it.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or n >= out.len) continue;
        var f = Frame{};
        var ok = false;
        if (std.mem.startsWith(u8, line, "at ")) { // JS: at fn (file:l:c) | at file:l:c ; JVM: at a.b(File.java:10)
            const body = line[3..];
            if (std.mem.lastIndexOfScalar(u8, body, '(')) |p| {
                f.func = std.mem.trim(u8, body[0..p], " ");
                const inner = std.mem.trimEnd(u8, body[p + 1 ..], ")");
                ok = splitLoc(inner, &f) or blk: {
                    const c = std.mem.lastIndexOfScalar(u8, inner, ':') orelse break :blk false;
                    f.file = inner[0..c];
                    f.line = num(inner[c + 1 ..]);
                    break :blk f.line > 0;
                };
            } else ok = splitLoc(body, &f);
        } else if (std.mem.startsWith(u8, line, "File \"")) { // Python
            const q = std.mem.indexOfScalarPos(u8, line, 6, '"') orelse continue;
            f.file = line[6..q];
            if (std.mem.indexOf(u8, line, "line ")) |li| {
                const rest = line[li + 5 ..];
                const e = std.mem.indexOfScalar(u8, rest, ',') orelse rest.len;
                f.line = num(rest[0..e]);
            }
            if (std.mem.indexOf(u8, line, ", in ")) |fi| f.func = line[fi + 5 ..];
            ok = f.line > 0;
        } else if (std.mem.indexOf(u8, line, ": 0x")) |p| { // Zig: path:l:c: 0xADDR in func (mod)
            ok = splitLoc(line[0..p], &f);
            if (std.mem.indexOf(u8, line, " in ")) |q| {
                const rest = line[q + 4 ..];
                f.func = rest[0 .. std.mem.indexOfScalar(u8, rest, ' ') orelse rest.len];
            }
        } else if (title.len == 0) {
            title = line;
        }
        if (ok) {
            f.internal = isInternal(f.file);
            out[n] = f;
            n += 1;
        }
    }
    return .{ .title = title, .frames = out[0..n] };
}

/// Count of hidden internal frames when collapsed.
pub fn hiddenCount(frames: []const Frame) usize {
    var k: usize = 0;
    for (frames) |f| k += @intFromBool(f.internal);
    return k;
}

test "parse zig, node, python, windows paths" {
    var buf: [16]Frame = undefined;
    const zig =
        \\error: TestUnexpectedResult
        \\C:\Users\dev\zevui\src\ui\calendar.zig:146:5: 0x127df37 in test.range (kit.zig)
        \\/opt/zig/lib/std/testing.zig:584:14: 0x1260469 in expect (std.zig)
    ;
    const t = parse(zig, &buf);
    try std.testing.expectEqualStrings("error: TestUnexpectedResult", t.title);
    try std.testing.expectEqual(@as(usize, 2), t.frames.len);
    try std.testing.expectEqualStrings("C:\\Users\\dev\\zevui\\src\\ui\\calendar.zig", t.frames[0].file);
    try std.testing.expectEqual(@as(u32, 146), t.frames[0].line);
    try std.testing.expectEqualStrings("test.range", t.frames[0].func);
    try std.testing.expect(t.frames[1].internal);
    const node =
        \\TypeError: x is not a function
        \\    at render (/app/src/view.js:12:7)
        \\    at /app/node_modules/lib/index.js:3:1
    ;
    const n = parse(node, &buf);
    try std.testing.expectEqualStrings("render", n.frames[0].func);
    try std.testing.expectEqual(@as(usize, 1), hiddenCount(n.frames));
    const py =
        \\Traceback (most recent call last):
        \\  File "main.py", line 10, in <module>
    ;
    const p = parse(py, &buf);
    try std.testing.expectEqual(@as(u32, 10), p.frames[0].line);
    try std.testing.expectEqualStrings("<module>", p.frames[0].func);
}
