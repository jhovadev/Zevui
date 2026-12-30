//! Prompt Input — chat composer: multiline text, attachments, submit/stop button state,
//! Enter to send / Shift+Enter newline, IME composition guard, tool toggles and model slot.
const std = @import("std");
const TextBuffer = @import("../../primitives/text_buffer.zig").TextBuffer;
const attachment = @import("../data_display/attachment.zig");

pub const ChatStatus = enum { ready, submitted, streaming, @"error" };
pub const ButtonMode = enum { send_disabled, send, stop, retry };

pub fn PromptInput(comptime cap: usize) type {
    return struct {
        const Self = @This();
        text: TextBuffer(cap) = .{},
        files: attachment.List(8) = .{},
        composing: bool = false, // IME in progress: Enter must not submit
        tools_on: u16 = 0,
        history: [16][]const u8 = undefined,
        history_len: usize = 0,
        history_pos: ?usize = null,

        pub fn canSubmit(p: *const Self) bool {
            return std.mem.trim(u8, p.text.text(), " \n\t").len > 0 or p.files.len > 0;
        }
        pub fn button(p: *const Self, status: ChatStatus) ButtonMode {
            return switch (status) {
                .submitted, .streaming => .stop,
                .@"error" => .retry,
                .ready => if (p.canSubmit()) .send else .send_disabled,
            };
        }
        pub const KeyResult = enum { none, submit, stop, newline };
        pub fn enter(p: *Self, shift: bool, status: ChatStatus) KeyResult {
            if (p.composing) return .none;
            if (shift) {
                _ = p.text.insert("\n");
                return .newline;
            }
            if (status == .streaming or status == .submitted) return .none; // Enter doesn't stop; button does
            return if (p.canSubmit()) .submit else .none;
        }
        pub fn escape(_: *Self, status: ChatStatus) KeyResult {
            return if (status == .streaming or status == .submitted) .stop else .none;
        }
        /// After submit the app takes the text; composer clears (history keeps a borrowed slice).
        pub fn clearAfterSubmit(p: *Self, sent: []const u8) void {
            if (p.history_len < p.history.len) {
                p.history[p.history_len] = sent;
                p.history_len += 1;
            }
            p.history_pos = null;
            p.text.clear();
            p.files.len = 0;
        }
        /// ArrowUp on an empty composer recalls previous prompts.
        pub fn recall(p: *Self) bool {
            if (p.text.len != 0 and p.history_pos == null) return false;
            if (p.history_len == 0) return false;
            const pos = if (p.history_pos) |x| x -| 1 else p.history_len - 1;
            p.history_pos = pos;
            p.text.setText(p.history[pos]);
            return true;
        }
        pub fn toggleTool(p: *Self, i: u4) void {
            p.tools_on ^= @as(u16, 1) << i;
        }
    };
}

test "composer behaviors" {
    var p = PromptInput(512){};
    try std.testing.expectEqual(ButtonMode.send_disabled, p.button(.ready));
    _ = p.text.insert("Hola");
    try std.testing.expectEqual(PromptInput(512).KeyResult.newline, p.enter(true, .ready));
    p.composing = true;
    try std.testing.expectEqual(PromptInput(512).KeyResult.none, p.enter(false, .ready));
    p.composing = false;
    try std.testing.expectEqual(PromptInput(512).KeyResult.submit, p.enter(false, .ready));
    p.clearAfterSubmit("Hola\n");
    try std.testing.expectEqual(ButtonMode.stop, p.button(.streaming));
    try std.testing.expect(p.recall());
    try std.testing.expectEqualStrings("Hola\n", p.text.text());
    try p.files.add(.{ .name = "a.png" });
    p.text.clear();
    try std.testing.expect(p.canSubmit());
}
