//! DVUI AI Elements, composed from the general adapters: Chat, Prompt Input, Model Selector,
//! Chain of Thought, Reasoning, Plan, Task, Tool, Subagent, Confirmation, Checkpoint, Context,
//! Sources, Inline Citation, Suggestion, Queue, Terminal, Test Results, Stack Trace (+ shared Message
//! and File Tree in data.zig). These are presentation components: no provider, network or execution.
//! Chain of Thought / Reasoning only show caller-supplied, user-facing summaries.
const std = @import("std");
const ui = @import("ui.zig");
const Color = @import("../core/color.zig").Color;
const Tokens = @import("../core/tokens.zig").Tokens;
const style = @import("../core/style.zig");
const msg_m = @import("../components/data_display/message.zig");
const chat_m = @import("../components/ai/chat.zig");
const prompt_m = @import("../components/ai/prompt_input.zig");
const model_m = @import("../components/ai/model_selector.zig");
const cot_m = @import("../components/ai/chain_of_thought.zig");
const reason_m = @import("../components/ai/reasoning.zig");
const plan_m = @import("../components/ai/plan.zig");
const task_m = @import("../components/ai/task.zig");
const tool_m = @import("../components/ai/tool.zig");
const sub_m = @import("../components/ai/subagent.zig");
const confirm_m = @import("../components/ai/confirmation.zig");
const context_m = @import("../components/ai/context.zig");
const sources_m = @import("../components/ai/sources.zig");
const cite_m = @import("../components/ai/inline_citation.zig");
const suggest_m = @import("../components/ai/suggestion.zig");
const term_m = @import("../components/ai/terminal.zig");
const tests_m = @import("../components/ai/test_results.zig");
const stack_m = @import("../components/ai/stack_trace.zig");
const att_m = @import("../components/data_display/attachment.zig");
const actions = @import("actions.zig");
const data = @import("data.zig");
const feedback = @import("feedback.zig");
const overlay = @import("overlay.zig");
const Src = ui.Src;

fn statusChip(t: *const Tokens, id: usize, label: []const u8, tone: style.Tone) void {
    const c = ui.toneColor(t, tone);
    var b = ui.row(@src(), t, id, .{ .fill = ui.dim(t, c, 0.15), .border = ui.dim(t, c, 0.5), .radius = 999, .pad = ui.Pad.xy(8, 0) });
    defer b.deinit();
    ui.dot(@src(), t, 0, c, 6, true);
    ui.text(@src(), t, 1, label, c, .body, true);
}
fn sectionHeader(t: *const Tokens, id: usize, open: bool, title: []const u8) bool {
    var r = ui.row(@src(), t, id, .{ .expand = .horizontal });
    defer r.deinit();
    const a = ui.ghost(@src(), t, 0, if (open) "v" else ">", t.colors.muted_foreground, true);
    const b = ui.ghost(@src(), t, 1, title, t.colors.foreground, true);
    return a or b;
}
fn surface(src: Src, t: *const Tokens, id: usize) ui.Box {
    return ui.col(src, t, id, .{ .fill = t.colors.card, .border = t.colors.border, .radius = t.radius.lg, .pad = ui.Pad.all(10), .expand = .horizontal, .margin = .{ .b = 6 } });
}

// ------------------------------------------------------------------ Chat / Prompt Input / Suggestion
pub const PromptAction = enum { none, submit, stop, retry };
/// Prompt Input: attachment chips, multiline text, tool toggles and a send/stop/retry button driven by
/// the model (`PromptInput(N)`). `edit` is the caller's NUL-terminated buffer mirrored into the model.
pub fn promptInput(src: Src, t: *const Tokens, id: usize, p: anytype, edit: []u8, status: prompt_m.ChatStatus, tools: []const []const u8, now_ms: u64) PromptAction {
    var c = ui.col(src, t, id, .{ .border = t.colors.input, .radius = t.radius.xl, .pad = ui.Pad.all(8), .fill = t.colors.background, .expand = .horizontal });
    defer c.deinit();
    if (p.files.len > 0) {
        var r = ui.row(@src(), t, 0, .{});
        defer r.deinit();
        var remove: ?usize = null;
        for (p.files.slice(), 0..) |a, i| if (data.attachment(@src(), t, i, a, true)) {
            remove = i;
        };
        if (remove) |i| _ = p.files.remove(i);
    }
    if (ui.entry(@src(), t, 1, edit, .{ .multiline = true, .placeholder = "Ask anything...", .width = 480, .height = 46 })) p.text.setText(ui.sliceZ(edit));
    var bar = ui.row(@src(), t, 2, .{ .expand = .horizontal });
    defer bar.deinit();
    if (actions.button(@src(), t, 0, "+ Attach", .{ .variant = .ghost, .size = .sm }, true))
        p.files.add(.{ .name = "notes.md", .size = 2048, .mime = "text/markdown" }) catch {};
    for (tools, 0..) |tool_name, i| {
        const on = (p.tools_on >> @intCast(i)) & 1 == 1;
        if (ui.button(@src(), t, 10 + i, tool_name, .{ .fill = if (on) t.colors.secondary else null, .text = if (on) t.colors.foreground else t.colors.muted_foreground, .border = t.colors.border, .radius = 999, .pad = ui.Pad.xy(8, 2) })) p.toggleTool(@intCast(i));
    }
    ui.spacer(@src(), t, 3, .horizontal);
    if (status == .streaming or status == .submitted) actions.spinnerDots(@src(), t, 4, t.colors.muted_foreground, 5, now_ms);
    return switch (p.button(status)) {
        .send_disabled => blk: {
            _ = actions.button(@src(), t, 5, "Send", .{ .size = .sm, .disabled = true }, true);
            break :blk .none;
        },
        .send => if (actions.button(@src(), t, 5, "Send", .{ .size = .sm }, true)) .submit else .none,
        .stop => if (actions.button(@src(), t, 5, "Stop", .{ .size = .sm, .variant = .secondary }, true)) .stop else .none,
        .retry => if (actions.button(@src(), t, 5, "Retry", .{ .size = .sm, .variant = .outline }, true)) .retry else .none,
    };
}
pub fn suggestion(src: Src, t: *const Tokens, id: usize, s: *suggest_m.State, items: []const []const u8) ?usize {
    var r = ui.row(src, t, id, .{});
    defer r.deinit();
    var picked: ?usize = null;
    for (items, 0..) |it, i| {
        if (ui.button(@src(), t, i, it, .{ .fill = t.colors.background, .text = t.colors.foreground, .border = t.colors.border, .radius = 999, .pad = ui.Pad.xy(12, 3) })) picked = s.pick(i);
    }
    return picked;
}
const ChatRowCtx = struct { chat: *const chat_m.Chat, t: *const Tokens, now_ms: u64 };
fn chatRow(ctx: ChatRowCtx, i: usize) void {
    var parts: [1]msg_m.Part = undefined;
    const m = ctx.chat.view(i, &parts);
    _ = data.message(@src(), ctx.t, i, m, .{ .now_ms = ctx.now_ms, .show_actions = i + 1 == ctx.chat.len() });
}
/// Chat: Message Scroller over the chat model + Suggestion bar + Prompt Input. On submit the text is
/// appended through `Chat.send` (the app streams replies with `delta`/`finish`). `gpa` is used only by
/// the chat model when a message is sent and to keep the scroller's height index in sync.
pub fn chat(src: Src, t: *const Tokens, id: usize, c: *chat_m.Chat, gpa: std.mem.Allocator, p: anytype, edit: []u8, suggestions: []const []const u8, sug: *suggest_m.State, height: f32, now_ms: u64) !PromptAction {
    var root = ui.col(src, t, id, .{ .expand = .horizontal });
    defer root.deinit();
    if (c.scroll.prefix.items.len != c.len() + 1) {
        var hs: [256]f32 = @splat(0);
        try c.scroll.setHeights(gpa, hs[0..@min(c.len(), hs.len)], 6);
        c.scroll.jumpToLatest();
    }
    data.messageScroller(@src(), t, 0, &c.scroll, c.len(), height, ChatRowCtx{ .chat = c, .t = t, .now_ms = now_ms }, chatRow);
    if (c.len() == 0) if (suggestion(@src(), t, 1, sug, suggestions)) |i| {
        ui.setZ(edit, suggestions[i]);
        p.text.setText(suggestions[i]);
    };
    const act = promptInput(@src(), t, 2, p, edit, c.status, &.{ "Search", "Reason" }, now_ms);
    switch (act) {
        .submit => {
            const body = p.text.text();
            try c.send(gpa, body);
            p.clearAfterSubmit(body);
            ui.setZ(edit, "");
        },
        .stop => c.stop(),
        .retry => c.retry(),
        .none => {},
    }
    return act;
}

// ------------------------------------------------------------------ Model Selector
/// Searchable model picker (Command over the models) with provider badge and context window.
pub fn modelSelector(src: Src, t: *const Tokens, id: usize, sel: anytype, models: []const model_m.Model, open: *bool, edit: []u8) ?usize {
    var c = ui.col(src, t, id, .{});
    defer c.deinit();
    var lb: [96]u8 = undefined;
    var cb: [24]u8 = undefined;
    const cur = if (sel.selected) |s| models[s] else null;
    const label = if (cur) |m| ui.fmt(&lb, "{s}  ({s}, {s})  v", .{ m.name, m.provider, model_m.contextLabel(m, &cb) }) else "Select a model  v";
    if (ui.button(@src(), t, 0, label, .{ .fill = t.colors.background, .text = t.colors.foreground, .border = t.colors.input, .radius = t.radius.md, .in_row = false })) {
        open.* = !open.*;
        if (open.*) sel.refresh(models);
    }
    if (!open.*) return null;
    if (overlay.command(@src(), t, 1, &sel.cmd, sel.entries[0..sel.n], edit, 360)) |hit| {
        _ = hit;
        if (sel.accept()) |m| {
            open.* = false;
            return m;
        }
        // accept() needs a highlight: command() set it from the click.
    }
    return null;
}

// ------------------------------------------------------------------ Chain of Thought / Reasoning
pub fn chainOfThought(src: Src, t: *const Tokens, id: usize, s: *cot_m.State, steps: []const cot_m.Step) void {
    var c = surface(src, t, id);
    defer c.deinit();
    var hb: [64]u8 = undefined;
    if (sectionHeader(t, 0, s.d.open, cot_m.State.header(steps, &hb))) s.d.toggle();
    if (!s.d.open) return;
    for (steps, 0..) |st, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .pad = .{} });
        defer r.deinit();
        {
            var rail = ui.col(@src(), t, 0, .{ .pad = ui.Pad.xy(4, 0) });
            defer rail.deinit();
            const color = switch (st.status) {
                .complete => t.colors.success,
                .active => t.colors.primary,
                .failed => t.colors.@"error",
                .pending => t.colors.muted_foreground,
            };
            ui.dot(@src(), t, 0, color, 10, false);
            if (i + 1 < steps.len) ui.rect(@src(), t, 1, .{ .fill = if (cot_m.State.connectorFilled(steps, i)) t.colors.primary else t.colors.border, .min_w = 2, .min_h = 18, .margin = .{ .l = 4 } });
        }
        var body = ui.col(@src(), t, 1, .{ .pad = .{ .l = 6 } });
        defer body.deinit();
        ui.text(@src(), t, 0, st.label, if (st.status == .pending) t.colors.muted_foreground else t.colors.foreground, .body, false);
        if (st.detail.len > 0) ui.muted(@src(), t, 1, st.detail, false);
        if (st.results.len > 0) {
            var rr = ui.row(@src(), t, 2, .{});
            defer rr.deinit();
            for (st.results, 0..) |res, k| data.badge(@src(), t, k, res, .secondary);
        }
    }
}
/// Reasoning: collapsible, auto-closing block that shows only the caller-provided summary.
pub fn reasoning(src: Src, t: *const Tokens, id: usize, s: *reason_m.State, summary: []const u8, now_ms: u64) void {
    s.update(now_ms, 1000);
    var c = surface(src, t, id);
    defer c.deinit();
    var hb: [48]u8 = undefined;
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, if (s.d.open) "v" else ">", t.colors.muted_foreground, true)) s.toggle();
        if (ui.ghost(@src(), t, 1, s.header(&hb), t.colors.muted_foreground, true)) s.toggle();
        if (s.streaming) actions.spinnerDots(@src(), t, 2, t.colors.muted_foreground, 5, now_ms);
    }
    if (s.d.open) {
        var b = ui.row(@src(), t, 1, .{ .border = t.colors.border, .bw = .{ .l = 2 }, .pad = .{ .l = 10 } });
        defer b.deinit();
        ui.muted(@src(), t, 0, summary, false);
    }
}

// ------------------------------------------------------------------ Plan / Task
pub fn plan(src: Src, t: *const Tokens, id: usize, s: *plan_m.State, title: []const u8, steps: []const plan_m.Step, now_ms: u64) void {
    var c = surface(src, t, id);
    defer c.deinit();
    var sb: [64]u8 = undefined;
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, title, t.colors.foreground, true)) s.d.toggle();
        ui.spacer(@src(), t, 1, .horizontal);
        ui.muted(@src(), t, 2, plan_m.State.summary(steps, &sb), true);
    }
    var ps = feedback.ProgressState{};
    ps.set(plan_m.State.progress(steps), now_ms);
    ps.shown.snap(ps.value.?);
    feedback.progress(@src(), t, 1, &ps, 320, false, now_ms);
    if (!s.d.open) return;
    for (steps, 0..) |st, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .pad = ui.Pad.xy(0, 1) });
        defer r.deinit();
        const done = st.status == .done;
        ui.rect(@src(), t, 0, .{ .fill = if (done) t.colors.success else null, .border = switch (st.status) {
            .failed => t.colors.@"error",
            .in_progress => t.colors.primary,
            else => t.colors.input,
        }, .radius = 3, .min_w = 12, .min_h = 12, .in_row = true, .margin = ui.Pad.xy(4, 0) });
        if (st.status == .in_progress) actions.spinnerDots(@src(), t, 1, t.colors.primary, 4, now_ms);
        ui.text(@src(), t, 2, st.title, if (done or st.status == .skipped) t.colors.muted_foreground else t.colors.foreground, .body, true);
        if (st.note.len > 0) ui.muted(@src(), t, 3, st.note, true);
    }
}
pub fn task(src: Src, t: *const Tokens, id: usize, s: *task_m.State, title: []const u8, items: []const task_m.Item, now_ms: u64) void {
    var c = surface(src, t, id);
    defer c.deinit();
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        const st = task_m.status(items);
        switch (st) {
            .running => actions.spinnerDots(@src(), t, 0, t.colors.primary, 5, now_ms),
            .done => ui.dot(@src(), t, 0, t.colors.success, 8, true),
            .failed => ui.dot(@src(), t, 0, t.colors.@"error", 8, true),
            .pending => ui.dot(@src(), t, 0, t.colors.muted_foreground, 8, true),
        }
        if (ui.ghost(@src(), t, 1, title, t.colors.foreground, true)) s.d.toggle();
        ui.spacer(@src(), t, 2, .horizontal);
        var fb: [24]u8 = undefined;
        ui.muted(@src(), t, 3, ui.fmt(&fb, "{d} file(s)", .{task_m.fileCount(items)}), true);
    }
    if (!s.d.open) return;
    for (items, 0..) |it, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .pad = .{ .l = 18 } });
        defer r.deinit();
        ui.dot(@src(), t, 0, switch (it.status) {
            .done => t.colors.success,
            .failed => t.colors.@"error",
            .running => t.colors.primary,
            .pending => t.colors.muted_foreground,
        }, 6, true);
        ui.text(@src(), t, 1, it.text, t.colors.foreground, .body, true);
        if (it.file.len > 0) data.badge(@src(), t, 2, it.file, .outline);
    }
}

// ------------------------------------------------------------------ Tool / Subagent / Confirmation
pub fn tool(src: Src, t: *const Tokens, id: usize, v: *tool_m.View, call: tool_m.Call, now_ms: u64) void {
    v.sync(call);
    var c = surface(src, t, id);
    defer c.deinit();
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, if (v.d.open) "v" else ">", t.colors.muted_foreground, true)) v.toggle();
        data.badge(@src(), t, 1, call.name, .outline);
        ui.spacer(@src(), t, 2, .horizontal);
        statusChip(t, 3, tool_m.statusLabel(call.phase), tool_m.statusTone(call.phase));
        var db: [24]u8 = undefined;
        ui.muted(@src(), t, 4, tool_m.durationLabel(call, now_ms, &db), true);
    }
    if (!v.d.open) return;
    if (call.input.len > 0) {
        ui.muted(@src(), t, 1, "Parameters", false);
        data.codeBlock(@src(), t, 2, call.input, .{ .lang = .json, .line_numbers = false }, null);
    }
    if (call.output.len > 0) {
        ui.muted(@src(), t, 3, "Result", false);
        data.codeBlock(@src(), t, 4, call.output, .{ .lang = .json, .line_numbers = false }, null);
    }
    if (call.error_text.len > 0) ui.text(@src(), t, 5, call.error_text, t.colors.@"error", .body, false);
}
pub fn subagent(src: Src, t: *const Tokens, id: usize, s: *sub_m.State, a: sub_m.Subagent, calls: []const tool_m.Call, now_ms: u64) void {
    var c = ui.col(src, t, id, .{ .fill = t.colors.card, .border = t.colors.border, .bw = .{ .l = 3, .t = 1, .r = 1, .b = 1 }, .radius = t.radius.lg, .pad = ui.Pad.all(10), .expand = .horizontal, .margin = .{ .l = sub_m.indent(a), .b = 6 } });
    defer c.deinit();
    const st = sub_m.derive(a, calls);
    const k = sub_m.counts(calls);
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, if (s.d.open) "v" else ">", t.colors.muted_foreground, true)) s.d.toggle();
        ui.text(@src(), t, 1, a.name, t.colors.foreground, .body, true);
        statusChip(t, 2, sub_m.statusLabel(st), switch (st) {
            .completed => .success,
            .failed, .cancelled => .destructive,
            .waiting_approval => .warning,
            .running => .info,
            .queued => .neutral,
        });
        ui.spacer(@src(), t, 3, .horizontal);
        var cb: [48]u8 = undefined;
        ui.muted(@src(), t, 4, ui.fmt(&cb, "{d}/{d} tools", .{ k.done, k.total }), true);
        var eb: [24]u8 = undefined;
        ui.muted(@src(), t, 5, sub_m.elapsed(a, now_ms, &eb), true);
    }
    ui.muted(@src(), t, 1, a.task, false);
    if (!s.d.open) return;
    for (calls, 0..) |cl, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .pad = .{ .l = 14 } });
        defer r.deinit();
        ui.dot(@src(), t, 0, ui.toneColor(t, tool_m.statusTone(cl.phase)), 6, true);
        ui.text(@src(), t, 1, cl.name, t.colors.foreground, .body, true);
        ui.muted(@src(), t, 2, tool_m.statusLabel(cl.phase), true);
    }
    if (a.summary.len > 0) ui.muted(@src(), t, 2, a.summary, false);
}
/// Approval card for sensitive actions. Returns true when a decision was taken this frame.
pub fn confirmation(src: Src, t: *const Tokens, id: usize, r: *confirm_m.Request, policy: *confirm_m.Policy) bool {
    var c = ui.col(src, t, id, .{ .fill = t.colors.card, .border = if (r.risk == .high) t.colors.destructive else t.colors.warning, .radius = t.radius.lg, .pad = ui.Pad.all(12), .expand = .horizontal, .margin = .{ .b = 6 } });
    defer c.deinit();
    {
        var h = ui.row(@src(), t, 0, .{});
        defer h.deinit();
        ui.text(@src(), t, 0, "Approval required", t.colors.foreground, .heading, true);
        data.badge(@src(), t, 1, r.tool, .outline);
        data.badge(@src(), t, 2, @tagName(r.risk), if (r.risk == .high) .destructive else .warning);
    }
    ui.muted(@src(), t, 1, r.summary, false);
    switch (r.decision) {
        .approved => {
            statusChip(t, 2, "Approved", .success);
            return false;
        },
        .denied => {
            statusChip(t, 2, "Rejected", .destructive);
            return false;
        },
        .pending => {},
    }
    var f = ui.row(@src(), t, 3, .{ .margin = .{ .t = 6 } });
    defer f.deinit();
    if (actions.button(@src(), t, 0, "Reject", .{ .variant = .outline, .size = .sm }, true)) {
        confirm_m.deny(r, "Rejected by user");
        return true;
    }
    if (actions.button(@src(), t, 1, "Always allow", .{ .variant = .ghost, .size = .sm }, true)) {
        confirm_m.approve(r, policy, true);
        return true;
    }
    if (actions.button(@src(), t, 2, "Approve", .{ .size = .sm, .variant = if (r.risk == .high) .destructive else .default }, true)) {
        confirm_m.approve(r, policy, false);
        return true;
    }
    return false;
}

// ------------------------------------------------------------------ Checkpoint / Context / Sources
/// Timeline of checkpoints; returns the message count to restore to once the user confirms.
pub fn checkpoints(src: Src, t: *const Tokens, id: usize, list: anytype) ?usize {
    var c = ui.col(src, t, id, .{ .expand = .horizontal });
    defer c.deinit();
    var restored: ?usize = null;
    for (list.items[0..list.len], 0..) |cp, i| {
        var r = ui.row(@src(), t, i, .{ .expand = .horizontal, .margin = ui.Pad.xy(0, 2) });
        defer r.deinit();
        ui.rect(@src(), t, 0, .{ .fill = t.colors.border, .min_w = 24, .min_h = 1, .in_row = true });
        ui.dot(@src(), t, 1, t.colors.primary, 8, true);
        ui.text(@src(), t, 2, cp.label, t.colors.foreground, .body, true);
        var mb: [24]u8 = undefined;
        ui.muted(@src(), t, 3, ui.fmt(&mb, "{d} messages", .{cp.message_count}), true);
        ui.rect(@src(), t, 4, .{ .fill = t.colors.border, .min_h = 1, .expand = .horizontal, .in_row = true });
        if (list.pending_restore == i) {
            if (actions.button(@src(), t, 5, "Cancel", .{ .variant = .ghost, .size = .sm }, true)) list.cancel();
            if (actions.button(@src(), t, 6, "Confirm restore", .{ .variant = .destructive, .size = .sm }, true)) restored = list.restore(i);
        } else if (actions.button(@src(), t, 5, "Restore", .{ .variant = .outline, .size = .sm }, true)) _ = list.restore(i);
    }
    return restored;
}
/// Token usage meter with tone thresholds, breakdown chips and optional cost.
pub fn context(src: Src, t: *const Tokens, id: usize, u: context_m.Usage, max: u64, prices: ?context_m.Prices) void {
    var c = surface(src, t, id);
    defer c.deinit();
    var lb: [64]u8 = undefined;
    {
        var r = ui.row(@src(), t, 0, .{ .expand = .horizontal });
        defer r.deinit();
        ui.text(@src(), t, 0, "Context window", t.colors.foreground, .body, true);
        ui.spacer(@src(), t, 1, .horizontal);
        ui.muted(@src(), t, 2, context_m.label(u, max, &lb), true);
    }
    const f = context_m.fraction(u, max);
    {
        var tr = ui.row(@src(), t, 1, .{ .fill = t.colors.secondary, .radius = 4, .min_w = 320, .min_h = 8, .pad = .{} });
        defer tr.deinit();
        ui.rect(@src(), t, 0, .{ .fill = ui.toneColor(t, context_m.tone(f)), .radius = 4, .min_w = 320 * std.math.clamp(f, 0, 1), .min_h = 8 });
    }
    var r = ui.row(@src(), t, 2, .{ .margin = .{ .t = 4 } });
    defer r.deinit();
    const parts = [_]struct { []const u8, u64 }{ .{ "input", u.input }, .{ "output", u.output }, .{ "reasoning", u.reasoning }, .{ "cached", u.cached } };
    for (parts, 0..) |p, i| {
        var b: [32]u8 = undefined;
        data.badge(@src(), t, i, ui.fmt(&b, "{s} {d}", .{ p[0], p[1] }), .secondary);
    }
    if (prices) |pr| {
        var cb: [24]u8 = undefined;
        ui.muted(@src(), t, 9, ui.fmt(&cb, "  ${d:.4}", .{context_m.cost(u, pr)}), true);
    }
}
pub fn sources(src: Src, t: *const Tokens, id: usize, s: *sources_m.State, list: []const cite_m.Source) ?usize {
    var c = ui.col(src, t, id, .{ .expand = .horizontal });
    defer c.deinit();
    var hb: [32]u8 = undefined;
    if (sectionHeader(t, 0, s.d.open, sources_m.header(list.len, &hb))) s.d.toggle();
    if (!s.d.open) return null;
    var opened: ?usize = null;
    for (list, 0..) |src_item, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .pad = .{ .l = 16 } });
        defer r.deinit();
        var nb: [8]u8 = undefined;
        data.badge(@src(), t, 0, ui.fmt(&nb, "{d}", .{i + 1}), .secondary);
        if (ui.ghost(@src(), t, 1, src_item.title, t.colors.primary, true)) opened = i;
        ui.muted(@src(), t, 2, cite_m.host(src_item.url), true);
    }
    return opened;
}
/// Compact citation pill; hovering shows a preview card with paging over the sources.
pub fn inlineCitation(src: Src, t: *const Tokens, id: usize, s: *cite_m.State, list: []const cite_m.Source, now_ms: u64) void {
    var r = ui.row(src, t, id, .{ .pad = .{} });
    defer r.deinit();
    var pb: [64]u8 = undefined;
    var pill = ui.row(@src(), t, 0, .{ .fill = t.colors.secondary, .radius = 999, .pad = ui.Pad.xy(6, 0), .in_row = true });
    ui.text(@src(), t, 0, cite_m.pill(list, &pb), t.colors.secondary_foreground, .body, true);
    const hot = ui.hovered(&pill);
    pill.deinit();
    if (s.intent.update(hot, false, now_ms) and list.len > 0) {
        const it = list[@min(s.page, list.len - 1)];
        var card = ui.col(@src(), t, 1, .{ .fill = t.colors.popover, .border = t.colors.border, .radius = t.radius.md, .pad = ui.Pad.all(8), .min_w = 220, .margin = .{ .l = 6 } });
        defer card.deinit();
        ui.text(@src(), t, 0, it.title, t.colors.popover_foreground, .body, false);
        ui.muted(@src(), t, 1, cite_m.host(it.url), false);
        if (it.snippet.len > 0) ui.muted(@src(), t, 2, it.snippet, false);
        if (list.len > 1) {
            var nr = ui.row(@src(), t, 3, .{});
            defer nr.deinit();
            if (ui.ghost(@src(), t, 0, "<", t.colors.muted_foreground, true)) s.prev(list.len);
            var nb: [16]u8 = undefined;
            ui.muted(@src(), t, 1, ui.fmt(&nb, "{d}/{d}", .{ s.page + 1, list.len }), true);
            if (ui.ghost(@src(), t, 2, ">", t.colors.muted_foreground, true)) s.next(list.len);
        }
    }
    if (s.intent.pending_since != null) ui.refresh();
}

// ------------------------------------------------------------------ Queue / Terminal / Tests / Stack
pub fn queue(src: Src, t: *const Tokens, id: usize, q: anytype) void {
    var c = surface(src, t, id);
    defer c.deinit();
    var hb: [32]u8 = undefined;
    ui.text(@src(), t, 0, ui.fmt(&hb, "Queue - {d} pending", .{q.pending()}), t.colors.foreground, .body, false);
    var op: enum { none, up, down, remove, done } = .none;
    var target: u32 = 0;
    for (q.items[0..q.len], 0..) |it, i| {
        var r = ui.row(@src(), t, 10 + i, .{ .expand = .horizontal });
        defer r.deinit();
        var on = it.done;
        if (@import("dvui").checkbox(@src(), &on, it.text, ui.opts(t, 0, .{ .text = if (it.done) t.colors.muted_foreground else t.colors.foreground }))) {
            op = .done;
            target = it.id;
        }
        ui.spacer(@src(), t, 1, .horizontal);
        if (ui.ghost(@src(), t, 2, "up", t.colors.muted_foreground, true)) {
            op = .up;
            target = it.id;
        }
        if (ui.ghost(@src(), t, 3, "down", t.colors.muted_foreground, true)) {
            op = .down;
            target = it.id;
        }
        if (ui.ghost(@src(), t, 4, "x", t.colors.muted_foreground, true)) {
            op = .remove;
            target = it.id;
        }
    }
    switch (op) {
        .none => {},
        .up => q.moveUp(target),
        .down => q.moveDown(target),
        .remove => _ = q.remove(target),
        .done => q.toggleDone(target),
    }
}
fn ansiColor(t: *const Tokens, a: term_m.AnsiColor) Color {
    return switch (a) {
        .red, .bright_red => Color.hex(0xf87171),
        .green, .bright_green => Color.hex(0x4ade80),
        .yellow, .bright_yellow => Color.hex(0xfbbf24),
        .blue, .bright_blue => Color.hex(0x60a5fa),
        .magenta, .bright_magenta => Color.hex(0xc084fc),
        .cyan, .bright_cyan => Color.hex(0x22d3ee),
        .black, .bright_black => Color.hex(0x71717a),
        else => blk: {
            _ = t;
            break :blk Color.hex(0xe4e4e7);
        },
    };
}
/// Read-only terminal output (ANSI colors parsed by the model, escape codes never shown). Returns true
/// when "Clear" was clicked (the buffer is cleared). Shows the last `max_lines` lines.
pub fn terminal(src: Src, t: *const Tokens, id: usize, buf: anytype, title: []const u8, running: bool, max_lines: usize, now_ms: u64) bool {
    var c = ui.col(src, t, id, .{ .fill = Color.hex(0x0a0a0c), .border = t.colors.border, .radius = t.radius.lg, .pad = .{}, .expand = .horizontal });
    defer c.deinit();
    var cleared = false;
    {
        var h = ui.row(@src(), t, 0, .{ .expand = .horizontal, .border = Color.hex(0x27272a), .bw = .{ .b = 1 }, .pad = ui.Pad.xy(10, 4) });
        defer h.deinit();
        ui.text(@src(), t, 0, title, Color.hex(0xa1a1aa), .body, true);
        if (running) actions.spinnerDots(@src(), t, 1, Color.hex(0x4ade80), 5, now_ms);
        ui.spacer(@src(), t, 2, .horizontal);
        if (ui.ghost(@src(), t, 3, "Clear", Color.hex(0xa1a1aa), true)) {
            buf.clear();
            cleared = true;
        }
    }
    var body = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(10, 6) });
    defer body.deinit();
    const n = buf.count;
    const from = n -| max_lines;
    var styl: term_m.Style = .{};
    for (from..n) |i| {
        var tb: [256]u8 = undefined;
        var spans: [16]term_m.Span = undefined;
        const res = term_m.parseAnsi(buf.line(i), styl, &tb, &spans);
        styl = res.end_style;
        var r = ui.row(@src(), t, i, .{ .pad = .{} });
        defer r.deinit();
        if (res.spans.len == 0) ui.text(@src(), t, 0, if (res.text.len == 0) " " else res.text, Color.hex(0xe4e4e7), .body, true);
        for (res.spans, 0..) |sp, k| ui.text(@src(), t, k + 1, res.text[sp.start..sp.end], ansiColor(t, sp.style.fg), .body, true);
    }
    return cleared;
}
/// Summary bar + filterable test list. `filter` is caller-owned.
pub fn testResults(src: Src, t: *const Tokens, id: usize, suites: []const tests_m.Suite, filter: *?tests_m.Status) void {
    var c = surface(src, t, id);
    defer c.deinit();
    const s = tests_m.summarize(suites);
    var hb: [96]u8 = undefined;
    ui.text(@src(), t, 0, tests_m.headline(s, &hb), t.colors.foreground, .body, false);
    {
        const total: f32 = @floatFromInt(@max(tests_m.total(s), 1));
        var bar = ui.row(@src(), t, 1, .{ .radius = 4, .pad = .{}, .margin = ui.Pad.xy(0, 4) });
        defer bar.deinit();
        const segs = [_]struct { usize, Color }{ .{ s.passed, t.colors.success }, .{ s.failed, t.colors.@"error" }, .{ s.skipped, t.colors.warning }, .{ s.running, t.colors.info } };
        for (segs, 0..) |sg, i| if (sg[0] > 0) ui.rect(@src(), t, i, .{ .fill = sg[1], .min_w = 360 * @as(f32, @floatFromInt(sg[0])) / total, .min_h = 8 });
    }
    {
        var fr = ui.row(@src(), t, 2, .{});
        defer fr.deinit();
        const opts = [_]?tests_m.Status{ null, .passed, .failed, .skipped };
        const names = [_][]const u8{ "All", "Passed", "Failed", "Skipped" };
        for (opts, 0..) |o, i| {
            const on = std.meta.eql(filter.*, o);
            if (ui.button(@src(), t, i, names[i], .{ .fill = if (on) t.colors.secondary else null, .text = t.colors.foreground, .border = t.colors.border, .radius = t.radius.sm, .pad = ui.Pad.xy(8, 2) })) filter.* = o;
        }
    }
    for (suites, 0..) |suite, si| {
        ui.muted(@src(), t, 100 + si, suite.name, false);
        var ob: [64]u32 = undefined;
        for (tests_m.ordered(suite.tests, filter.*, &ob)) |ti| {
            const te = suite.tests[ti];
            var r = ui.row(@src(), t, 1000 * (si + 1) + ti, .{ .expand = .horizontal, .pad = .{ .l = 10 } });
            defer r.deinit();
            ui.dot(@src(), t, 0, switch (te.status) {
                .passed => t.colors.success,
                .failed => t.colors.@"error",
                .skipped => t.colors.warning,
                .running => t.colors.info,
            }, 7, true);
            ui.text(@src(), t, 1, te.name, t.colors.foreground, .body, true);
            if (te.err.len > 0) ui.text(@src(), t, 2, te.err, t.colors.@"error", .body, true);
            ui.spacer(@src(), t, 3, .horizontal);
            var db: [16]u8 = undefined;
            ui.muted(@src(), t, 4, ui.fmt(&db, "{d} ms", .{te.duration_ms}), true);
        }
    }
}
/// Structured stack frames with file:line, internal frames collapsible (`show_internal` caller-owned).
pub fn stackTrace(src: Src, t: *const Tokens, id: usize, tr: stack_m.Trace, show_internal: *bool) void {
    var c = ui.col(src, t, id, .{ .fill = t.colors.card, .border = t.colors.destructive, .radius = t.radius.lg, .pad = ui.Pad.all(10), .expand = .horizontal });
    defer c.deinit();
    ui.text(@src(), t, 0, tr.title, t.colors.destructive, .body, false);
    for (tr.frames, 0..) |f, i| {
        if (f.internal and !show_internal.*) continue;
        var r = ui.row(@src(), t, 10 + i, .{ .pad = .{ .l = 10 } });
        defer r.deinit();
        ui.muted(@src(), t, 0, "at", true);
        ui.text(@src(), t, 1, if (f.func.len > 0) f.func else "<anonymous>", if (f.internal) t.colors.muted_foreground else t.colors.foreground, .body, true);
        var lb: [200]u8 = undefined;
        ui.text(@src(), t, 2, ui.fmt(&lb, "{s}:{d}:{d}", .{ f.file, f.line, f.col }), if (f.internal) t.colors.muted_foreground else t.colors.info, .body, true);
    }
    const hidden = stack_m.hiddenCount(tr.frames);
    if (hidden > 0) {
        var hb: [40]u8 = undefined;
        if (ui.ghost(@src(), t, 1, if (show_internal.*) "Hide internal frames" else ui.fmt(&hb, "Show {d} internal frame(s)", .{hidden}), t.colors.muted_foreground, false)) show_internal.* = !show_internal.*;
    }
}
