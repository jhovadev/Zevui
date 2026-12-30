//! Page 4 — AI Elements: Chat (Message, Bubble, Message Scroller, Prompt Input), Reasoning,
//! Chain of Thought, Tool, Confirmation, Inline Citation, Sources, Suggestion, Checkpoint,
//! Context, Model Selector, Plan, Task, Queue, Subagent, File Tree, Terminal, Test Results,
//! Stack Trace.
const std = @import("std");
const kit = @import("zevui_ui_kit");
const Ctx = @import("ctx.zig").Ctx;
const g = kit.geometry;
const style = kit.style;
const ai = kit.ai;
const dd = kit.data_display;

pub fn draw(x: *const Ctx) !void {
    const t = x.t;
    const m = t.metrics;
    const gpa = x.d.gpa;

    // ---------------- Chat column ----------------
    const chat_r = g.Rect{ .x = 16, .y = 16, .w = 640, .h = 668 };
    try x.d.box(chat_r, style.surface(t, .card), t.radius.lg);
    // header: model selector trigger + context meter
    var sel = ai.model_selector.Selector(8){};
    const models = [_]ai.model_selector.Model{
        .{ .id = "local-qwen", .name = "Qwen Local 7B", .provider = "Local", .local = true, .context = 32_768, .caps = .{ .tools = true } },
        .{ .id = "acme-pro", .name = "Acme Pro", .provider = "Acme", .context = 200_000, .caps = .{ .tools = true, .vision = true, .reasoning = true } },
    };
    sel.refresh(&models);
    sel.cmd.move(.next, sel.entries[0..sel.n]);
    _ = sel.accept();
    const trig = g.Rect{ .x = chat_r.x + 12, .y = chat_r.y + 10, .w = 150, .h = m.control_h };
    try x.d.box(trig, style.control(t, .ghost, .{ .hovered = true }), t.radius.md);
    try x.textL(.{ .x = trig.x + 10, .y = trig.y, .w = 120, .h = trig.h }, models[sel.selected.?].name, t.type.body, t.colors.foreground);
    try x.chevron(trig.right() - 12, trig.y + trig.h / 2, .down, t.colors.muted_foreground);
    const usage = ai.context.Usage{ .input = 61_200, .output = 8_400, .reasoning = 2_100, .cached = 40_000 };
    const frac = ai.context.fraction(usage, 200_000);
    var cb: [48]u8 = undefined;
    const ctx_label = ai.context.label(usage, 200_000, &cb);
    const cx = chat_r.right() - 30;
    try x.d.push(.{ .circle = .{ .c = .{ .x = cx, .y = chat_r.y + 24 }, .r = 9, .stroke = t.colors.secondary, .w = 3 } });
    try x.d.push(.{ .arc = .{ .c = .{ .x = cx, .y = chat_r.y + 24 }, .r = 9, .start = -std.math.pi / 2.0, .end = -std.math.pi / 2.0 + frac * 2 * std.math.pi, .color = x.toneColor(ai.context.tone(frac)), .w = 3 } });
    try x.d.label(cx - 16, chat_r.y + 28, ctx_label, t.type.small, t.colors.muted_foreground, .end);
    try x.hline(chat_r.x, chat_r.right(), chat_r.y + 46);

    // conversation store (real Chat model)
    var chat = ai.chat.Chat{};
    defer chat.deinit(gpa);
    try chat.send(gpa, "¿Cómo instalo solo Button, Card y Dialog en otro proyecto Zevui?");
    try chat.delta(gpa, "Usa el CLI nativo: resuelve dependencias, verifica SHA-256 y no sobrescribe archivos modificados.");
    chat.finish(true);
    try chat.send(gpa, "¿Y si cambié button.zig localmente?");
    try chat.delta(gpa, "`zevui update` lo detecta y conserva tu versión");
    var y = chat_r.y + 60;
    // user bubble
    {
        const txt = chat.text(0);
        const bw = @min(dd.bubble.maxWidth(chat_r.w - 40), x.width(txt, t.type.body) + 28);
        const br = g.Rect{ .x = chat_r.right() - 16 - bw, .y = y, .w = bw, .h = 34 };
        try x.d.box(br, dd.bubble.paint(t, .default, .end), dd.bubble.radii(t, .end, .single).tl);
        try x.textL(.{ .x = br.x + 14, .y = br.y, .w = bw, .h = br.h }, txt, t.type.body, dd.bubble.paint(t, .default, .end).text);
        y += 46;
    }
    // assistant: avatar + reasoning + chain of thought + tool + text + citation + sources + actions
    {
        const ax = chat_r.x + 16;
        try x.d.push(.{ .circle = .{ .c = .{ .x = ax + 12, .y = y + 12 }, .r = 12, .fill = t.colors.primary } });
        try x.textC(.{ .x = ax, .y = y, .w = 24, .h = 24 }, "Z", t.type.small, t.colors.primary_foreground);
        const bx = ax + 36;
        var rs = ai.reasoning.State{};
        rs.begin(0);
        rs.finish(4200);
        rs.update(6000, 1000);
        var hb: [40]u8 = undefined;
        try x.text(bx, y + 16, rs.header(&hb), t.type.small, t.colors.muted_foreground);
        try x.chevron(bx + x.width(rs.header(&hb), t.type.small) + 10, y + 12, if (rs.d.open) .up else .down, t.colors.muted_foreground);
        y += 28;
        // chain of thought (visible steps only)
        const steps = [_]ai.chain_of_thought.Step{
            .{ .label = "Read registry manifests", .status = .complete, .results = &.{ "button.json", "dialog.json" } },
            .{ .label = "Resolve dependency closure", .status = .complete },
            .{ .label = "Check local modifications", .status = .active },
        };
        for (steps, 0..) |s, i| {
            const sy = y + @as(f32, @floatFromInt(i)) * 22;
            const col = if (s.status == .complete) t.colors.success else if (s.status == .active) t.colors.info else t.colors.muted_foreground;
            try x.dot(bx + 5, sy + 10, 4, col);
            if (ai.chain_of_thought.State.connectorFilled(&steps, i)) try x.d.push(.{ .line = .{ .a = .{ .x = bx + 5, .y = sy + 15 }, .b = .{ .x = bx + 5, .y = sy + 27 }, .color = t.colors.success } });
            try x.text(bx + 16, sy + 14, s.label, t.type.small, if (s.status == .active) t.colors.foreground else t.colors.muted_foreground);
            var chx = bx + 200;
            for (s.results) |rlt| {
                const w = x.width(rlt, t.type.small) + 12;
                try x.rect(.{ .x = chx, .y = sy + 2, .w = w, .h = 17 }, t.colors.muted, null, 8);
                try x.textC(.{ .x = chx, .y = sy + 2, .w = w, .h = 17 }, rlt, t.type.small, t.colors.muted_foreground);
                chx += w + 4;
            }
        }
        y += 70;
        // tool card
        var call = ai.tool.Call{ .id = 7, .name = "registry.resolve", .started_ms = 0, .input = "{ \"ids\": [\"button\", \"card\", \"dialog\"] }" };
        _ = ai.tool.advance(&call, .input_available, 10);
        _ = ai.tool.advance(&call, .running, 20);
        _ = ai.tool.advance(&call, .output_available, 340);
        const tr = g.Rect{ .x = bx, .y = y, .w = chat_r.right() - 16 - bx, .h = 62 };
        try x.d.box(tr, style.surface(t, .card), t.radius.md);
        try x.text(tr.x + 12, tr.y + 20, call.name, t.type.small, t.colors.foreground);
        var db: [16]u8 = undefined;
        const bdg = ai.tool.statusLabel(call.phase);
        const bw = try x.badge(tr.right() - 12 - (x.width(bdg, t.type.small) + 14), tr.y + 7, bdg, .success);
        _ = bw;
        try x.d.label(tr.right() - 100, tr.y + 20, ai.tool.durationLabel(call, 0, &db), t.type.small, t.colors.muted_foreground, .end);
        try x.rect(.{ .x = tr.x + 10, .y = tr.y + 30, .w = tr.w - 20, .h = 24 }, t.colors.muted, null, t.radius.sm);
        try x.text(tr.x + 18, tr.y + 46, call.input, t.type.code, t.colors.foreground);
        y += 72;
        // answer text with inline citation
        const ans = chat.text(1);
        var wl: [6]dd.typography.Line = undefined;
        const ls = dd.typography.wrap(ans, chat_r.right() - 24 - bx, t.type.body.size, approxMeasure, null, &wl);
        for (ls, 0..) |l, li| try x.text(bx, y + 14 + @as(f32, @floatFromInt(li)) * t.type.body.line_height, ans[l.start..l.end], t.type.body, t.colors.foreground);
        y += @as(f32, @floatFromInt(ls.len - 1)) * t.type.body.line_height;
        const srcs = [_]ai.inline_citation.Source{ .{ .title = "Zevui components", .url = "https://github.com/jhovadev/Zevui/docs/components.md" }, .{ .title = "shadcn/ui", .url = "https://ui.shadcn.com/docs/components" }, .{ .title = "shadcn/ui", .url = "https://ui.shadcn.com/docs/components" } };
        var pb: [48]u8 = undefined;
        const pill = ai.inline_citation.pill(srcs[0..2], &pb);
        const pw = x.width(pill, t.type.small) + 14;
        try x.rect(.{ .x = bx, .y = y + 22, .w = pw, .h = 18 }, t.colors.secondary, null, 9);
        try x.textC(.{ .x = bx, .y = y + 22, .w = pw, .h = 18 }, pill, t.type.small, t.colors.secondary_foreground);
        var ub: [8]u32 = undefined;
        var sh: [32]u8 = undefined;
        try x.text(bx + pw + 12, y + 35, ai.sources.header(ai.sources.unique(&srcs, &ub).len, &sh), t.type.small, t.colors.primary);
        // message actions from the Message model
        var parts: [1]dd.message.Part = undefined;
        var acts: [8]dd.message.Action = undefined;
        var axp = bx;
        for (dd.message.actionsFor(chat.view(1, &parts), &acts)) |a| {
            try x.text(axp, y + 62, @tagName(a), t.type.small, t.colors.muted_foreground);
            axp += x.width(@tagName(a), t.type.small) + 14;
        }
        y += 74;
    }
    // checkpoint marker
    {
        var cps = ai.checkpoint.List(4){};
        cps.create("Checkpoint · before update", 2, 0);
        try x.d.push(.{ .line = .{ .a = .{ .x = chat_r.x + 16, .y = y + 8 }, .b = .{ .x = chat_r.right() - 16, .y = y + 8 }, .color = t.colors.border, .dash = true } });
        const lw = x.width(cps.items[0].label, t.type.small) + 20;
        try x.rect(.{ .x = chat_r.x + (chat_r.w - lw) / 2, .y = y, .w = lw, .h = 17 }, t.colors.card, null, 0);
        try x.textC(.{ .x = chat_r.x, .y = y, .w = chat_r.w, .h = 17 }, cps.items[0].label, t.type.small, t.colors.muted_foreground);
        y += 26;
    }
    // second exchange: user + streaming assistant + confirmation
    {
        const txt = chat.text(2);
        const bw = x.width(txt, t.type.body) + 28;
        const br = g.Rect{ .x = chat_r.right() - 16 - bw, .y = y, .w = bw, .h = 34 };
        try x.d.box(br, dd.bubble.paint(t, .default, .end), t.radius.xl);
        try x.textL(.{ .x = br.x + 14, .y = br.y, .w = bw, .h = br.h }, txt, t.type.body, t.colors.primary_foreground);
        y += 44;
        const bx = chat_r.x + 52;
        var parts: [1]dd.message.Part = undefined;
        const msg = chat.view(3, &parts);
        try x.text(bx, y + 14, chat.text(3), t.type.body, t.colors.foreground);
        if (msg.showCursor()) try x.rect(.{ .x = bx + x.width(chat.text(3), t.type.body) + 3, .y = y + 2, .w = 7, .h = 15 }, t.colors.foreground, null, 1);
        y += 26;
        var pol = ai.confirmation.Policy{};
        var req = ai.confirmation.Request{ .tool = "fs.write", .summary = "Overwrite framework/src/ui/button.zig (locally modified)", .risk = .high };
        ai.confirmation.open(&req, pol);
        _ = &pol;
        const cr = g.Rect{ .x = bx, .y = y, .w = chat_r.right() - 16 - bx, .h = 70 };
        try x.d.box(cr, .{ .fill = t.colors.warning.withAlpha(22), .text = t.colors.foreground, .border = t.colors.warning.withAlpha(120) }, t.radius.md);
        try x.text(cr.x + 12, cr.y + 20, "Approval required · fs.write (high risk)", t.type.small, t.colors.warning);
        try x.text(cr.x + 12, cr.y + 38, req.summary, t.type.small, t.colors.foreground);
        _ = try x.buttonAuto(cr.right() - 170, cr.y + 38 - 2, "Deny", .default, .{ .focused = !ai.confirmation.defaultFocusApprove(req) });
        _ = try x.buttonAuto(cr.right() - 100, cr.y + 38 - 2, "Approve", .outline, .{});
        y += 80;
    }
    // suggestions + prompt input
    {
        const sugg = [_][]const u8{ "Show dependency graph", "Run zevui doctor", "Explain checksums" };
        var sx = chat_r.x + 16;
        for (sugg) |s| {
            const w = x.width(s, t.type.small) + 22;
            try x.d.box(.{ .x = sx, .y = y, .w = w, .h = 26 }, style.control(t, .outline, .{}), 13);
            try x.textC(.{ .x = sx, .y = y, .w = w, .h = 26 }, s, t.type.small, t.colors.foreground);
            sx += w + 6;
        }
        y += 34;
        var pi = ai.prompt_input.PromptInput(512){};
        _ = pi.text.insert("Genera el lockfile para button, card y dialog");
        try pi.files.add(.{ .name = "zevui.zon", .size = 2_048 });
        const pr = g.Rect{ .x = chat_r.x + 16, .y = y, .w = chat_r.w - 32, .h = chat_r.bottom() - 12 - y };
        try x.d.box(pr, style.field(t, .{ .focused = true }), t.radius.lg);
        for (pi.files.slice(), 0..) |f, i| {
            const w = x.width(f.name, t.type.small) + 30;
            const fr = g.Rect{ .x = pr.x + 10 + @as(f32, @floatFromInt(i)) * (w + 6), .y = pr.y + 8, .w = w, .h = 20 };
            try x.rect(fr, t.colors.secondary, null, t.radius.sm);
            try x.textL(.{ .x = fr.x + 8, .y = fr.y, .w = w, .h = fr.h }, f.name, t.type.small, t.colors.secondary_foreground);
        }
        try x.text(pr.x + 12, pr.y + 46, pi.text.text(), t.type.body, t.colors.foreground);
        const mode = pi.button(chat.status);
        const btn = g.Rect{ .x = pr.right() - 40, .y = pr.bottom() - 36, .w = 30, .h = 30 };
        try x.d.box(btn, style.control(t, .default, .{}), 15);
        if (mode == .stop) try x.rect(.{ .x = btn.x + 10, .y = btn.y + 10, .w = 10, .h = 10 }, t.colors.primary_foreground, null, 2) else try x.textC(btn, "↑", t.type.h4, t.colors.primary_foreground);
        if (pr.h > 76) try x.text(pr.x + 12, pr.bottom() - 16, "Enter to send · Shift+Enter newline · Esc to stop", t.type.small, t.colors.muted_foreground);
    }

    // ---------------- Right column ----------------
    // Plan
    var r = try x.section(.{ .x = 670, .y = 16, .w = 350, .h = 170 }, "Plan · Task · Queue");
    {
        const steps = [_]ai.plan.Step{ .{ .title = "Audit registry & CLI", .status = .done }, .{ .title = "Implement 86 component models", .status = .done }, .{ .title = "DVUI adapters (in repo)", .status = .in_progress }, .{ .title = "Publish package", .status = .todo } };
        var sb: [24]u8 = undefined;
        try x.d.label(r.right(), r.y - 10, ai.plan.State.summary(&steps, &sb), t.type.small, t.colors.muted_foreground, .end);
        for (steps, 0..) |s, i| {
            const sy = r.y + @as(f32, @floatFromInt(i)) * 20;
            const col = switch (s.status) {
                .done => t.colors.success,
                .in_progress => t.colors.info,
                else => t.colors.muted_foreground,
            };
            try x.d.push(.{ .circle = .{ .c = .{ .x = r.x + 6, .y = sy + 9 }, .r = 5, .stroke = col, .fill = if (s.status == .done) col else null, .w = 1.4 } });
            try x.text(r.x + 18, sy + 13, s.title, t.type.small, if (s.status == .todo) t.colors.muted_foreground else t.colors.foreground);
        }
        const p = ai.plan.State.progress(&steps);
        try x.rect(.{ .x = r.x, .y = r.y + 84, .w = r.w, .h = 4 }, t.colors.secondary, null, 2);
        try x.rect(.{ .x = r.x, .y = r.y + 84, .w = r.w * p, .h = 4 }, t.colors.primary, null, 2);
        var q = ai.queue.Queue(4){};
        _ = try q.push("Regenerate registry snapshot", 0);
        _ = try q.push("Run zevui doctor", 0);
        var qb: [32]u8 = undefined;
        try x.text(r.x, r.y + 108, std.fmt.bufPrint(&qb, "Queue · {d} pending", .{q.pending()}) catch "", t.type.small, t.colors.muted_foreground);
        try x.text(r.x + 122, r.y + 108, q.items[0].text, t.type.small, t.colors.foreground);
        const items = [_]ai.task.Item{ .{ .text = "Read button.zig", .status = .done, .file = "button.zig" }, .{ .text = "Diff with registry", .status = .running } };
        var fb: [32]u8 = undefined;
        try x.text(r.x, r.y + 128, std.fmt.bufPrint(&fb, "Task · {s} · {d} file", .{ @tagName(ai.task.status(&items)), ai.task.fileCount(&items) }) catch "", t.type.small, t.colors.info);
    }
    // Subagent
    r = try x.section(.{ .x = 1030, .y = 16, .w = 354, .h = 170 }, "Subagent");
    {
        const calls = [_]ai.tool.Call{ .{ .id = 1, .name = "zig build test", .phase = .output_available }, .{ .id = 2, .name = "fs.write", .phase = .approval_requested }, .{ .id = 3, .name = "grep", .phase = .output_available } };
        const sa = ai.subagent.Subagent{ .name = "tester", .task = "Run kit tests in ReleaseSafe", .status = .running, .started_ms = 0, .depth = 0 };
        const st = ai.subagent.derive(sa, &calls);
        const cnt = ai.subagent.counts(&calls);
        try x.text(r.x, r.y + 12, sa.name, t.type.h4, t.colors.foreground);
        _ = try x.badge(r.x + 60, r.y, ai.subagent.statusLabel(st), .warning);
        var eb: [16]u8 = undefined;
        try x.d.label(r.right(), r.y + 12, ai.subagent.elapsed(sa, 83_000, &eb), t.type.small, t.colors.muted_foreground, .end);
        try x.text(r.x, r.y + 34, sa.task, t.type.small, t.colors.muted_foreground);
        var kb: [64]u8 = undefined;
        try x.text(r.x, r.y + 58, std.fmt.bufPrint(&kb, "{d} tool calls · {d} done · {d} awaiting approval", .{ cnt.total, cnt.done, cnt.approval }) catch "", t.type.small, t.colors.foreground);
        for (calls, 0..) |c, i| {
            const cy = r.y + 74 + @as(f32, @floatFromInt(i)) * 20;
            try x.statusDot(r.x + 16 + 4, cy + 8, ai.tool.statusTone(c.phase));
            try x.text(r.x + 30, cy + 12, c.name, t.type.code, t.colors.foreground);
            try x.d.label(r.right(), cy + 12, ai.tool.statusLabel(c.phase), t.type.small, t.colors.muted_foreground, .end);
        }
    }
    // File tree
    r = try x.section(.{ .x = 670, .y = 196, .w = 350, .h = 220 }, "File Tree");
    {
        const nodes = [_]kit.primitives.tree.Node{
            .{ .label = "framework", .depth = 0, .branch = true },
            .{ .label = "src", .depth = 1, .branch = true },
            .{ .label = "ui", .depth = 2, .branch = true },
            .{ .label = "button.zig", .depth = 3 },
            .{ .label = "dialog.zig", .depth = 3 },
            .{ .label = "root.zig", .depth = 2 },
            .{ .label = "registry", .depth = 0, .branch = true },
            .{ .label = "button.json", .depth = 1 },
            .{ .label = "build.zig", .depth = 0 },
        };
        var ft = try ai.file_tree.FileTree.init(gpa, &nodes);
        defer ft.deinit(gpa);
        ft.changes = &.{ .none, .none, .none, .modified, .added, .none, .none, .none, .none };
        ft.reveal(4);
        _ = ft.activate(3);
        var it = ft.t.visible();
        var k: f32 = 0;
        while (it.next()) |i| : (k += 1) {
            const ry = r.y + k * 22;
            const n = nodes[i];
            if (ft.selected == i) try x.rect(.{ .x = r.x - 4, .y = ry, .w = r.w + 8, .h = 21 }, t.colors.accent, null, t.radius.sm);
            const ix = r.x + @as(f32, @floatFromInt(n.depth)) * 14;
            if (n.branch) try x.chevron(ix + 4, ry + 10, if (ft.t.isExpanded(i)) .down else .right, t.colors.muted_foreground);
            const ic = ft.icon(i);
            try x.rect(.{ .x = ix + 14, .y = ry + 5, .w = 11, .h = 11 }, if (std.mem.startsWith(u8, ic, "folder")) t.colors.chart[3].withAlpha(180) else t.colors.muted_foreground.withAlpha(120), null, 2);
            try x.text(ix + 30, ry + 15, n.label, t.type.body, t.colors.foreground);
            const ch = if (i < ft.changes.len) ft.changes[i] else .none;
            if (ch != .none) try x.d.label(r.right(), ry + 15, if (ch == .added) "A" else "M", t.type.small, if (ch == .added) t.colors.success else t.colors.warning, .end) else if (n.branch and ft.folderChanged(i)) try x.dot(r.right() - 4, ry + 11, 3, t.colors.warning);
        }
    }
    // Test results
    r = try x.section(.{ .x = 1030, .y = 196, .w = 354, .h = 220 }, "Test Results · Stack Trace");
    {
        const tests = [_]ai.test_results.Test{ .{ .name = "calendar range selection", .status = .failed, .duration_ms = 3, .err = "TestUnexpectedResult" }, .{ .name = "data table sort/filter", .status = .passed, .duration_ms = 4 }, .{ .name = "toast lifetimes", .status = .passed, .duration_ms = 1 }, .{ .name = "dvui adapter smoke", .status = .skipped } };
        const s = ai.test_results.summarize(&.{.{ .name = "kit", .tests = &tests }});
        var hb: [64]u8 = undefined;
        try x.text(r.x, r.y + 12, ai.test_results.headline(s, &hb), t.type.small, t.colors.foreground);
        const tot: f32 = @floatFromInt(ai.test_results.total(s));
        const bw = r.w;
        var bx = r.x;
        for ([_]struct { n: usize, c: kit.Color }{ .{ .n = s.passed, .c = t.colors.success }, .{ .n = s.failed, .c = t.colors.destructive }, .{ .n = s.skipped, .c = t.colors.muted_foreground } }) |seg| {
            const w = bw * @as(f32, @floatFromInt(seg.n)) / tot;
            try x.rect(.{ .x = bx, .y = r.y + 20, .w = w, .h = 6 }, seg.c, null, 0);
            bx += w;
        }
        var ob: [8]u32 = undefined;
        for (ai.test_results.ordered(&tests, null, &ob), 0..) |ti, k| {
            const ty = r.y + 36 + @as(f32, @floatFromInt(k)) * 19;
            const tn: style.Tone = switch (tests[ti].status) {
                .passed => .success,
                .failed => .destructive,
                else => .neutral,
            };
            try x.statusDot(r.x + 4, ty + 7, tn);
            try x.text(r.x + 14, ty + 11, tests[ti].name, t.type.small, t.colors.foreground);
        }
        const trace_src = "error: TestUnexpectedResult\nC:\\zevui\\framework\\src\\ui\\components\\data_display\\calendar.zig:146:5: 0x127df37 in test.range (kit.zig)\n/opt/zig/lib/std/testing.zig:584:14: 0x1260469 in expect (std.zig)";
        var fbuf: [8]ai.stack_trace.Frame = undefined;
        const tr = ai.stack_trace.parse(trace_src, &fbuf);
        const sr = g.Rect{ .x = r.x, .y = r.y + 116, .w = r.w, .h = 62 };
        try x.rect(sr, t.colors.destructive.withAlpha(18), t.colors.destructive.withAlpha(90), t.radius.md);
        try x.text(sr.x + 8, sr.y + 16, tr.title, t.type.code, t.colors.destructive);
        for (tr.frames, 0..) |f, k| {
            var lb: [96]u8 = undefined;
            const base = if (std.mem.lastIndexOfAny(u8, f.file, "/\\")) |p| f.file[p + 1 ..] else f.file;
            try x.text(sr.x + 16, sr.y + 34 + @as(f32, @floatFromInt(k)) * 16, std.fmt.bufPrint(&lb, "at {s} ({s}:{d}:{d}){s}", .{ f.func, base, f.line, f.col, if (f.internal) "  · std" else "" }) catch "", t.type.code, if (f.internal) t.colors.muted_foreground else t.colors.foreground);
        }
    }
    // Terminal
    r = try x.section(.{ .x = 670, .y = 426, .w = 714, .h = 258 }, "Terminal (read-only, ANSI, CR progress)");
    {
        var term = ai.terminal.Buffer(64, 160){};
        term.write("$ zig build test --summary all\n");
        term.write("compile test debug native \x1b[2m[0%]\x1b[0m\rcompile test debug native \x1b[32msuccess\x1b[0m\n");
        term.write("\x1b[1;32mBuild Summary:\x1b[0m 3/3 steps succeeded; \x1b[1m122/122\x1b[0m tests passed\n");
        term.write("$ zevui add button card dialog --dry-run\n");
        term.write("  \x1b[36m+\x1b[0m framework/src/ui/components/actions/button.zig\n  \x1b[36m+\x1b[0m framework/src/ui/core/style.zig \x1b[2m(dependency)\x1b[0m\n  \x1b[33m~\x1b[0m framework/src/ui/components/overlays/dialog.zig \x1b[33mmodified locally — skipped\x1b[0m\n");
        const tr = g.Rect{ .x = r.x, .y = r.y, .w = r.w, .h = r.h - 4 };
        try x.rect(tr, kit.Color.hex(0x0b0b0d), t.colors.border, t.radius.md);
        var st: ai.terminal.Style = .{};
        for (0..term.count) |i| {
            var tb: [200]u8 = undefined;
            var spans: [16]ai.terminal.Span = undefined;
            const res = ai.terminal.parseAnsi(term.line(i), st, &tb, &spans);
            st = res.end_style;
            var lx = tr.x + 12;
            const ly = tr.y + 22 + @as(f32, @floatFromInt(i)) * 19;
            for (res.spans) |sp| {
                const s = res.text[sp.start..sp.end];
                const col = ansi(sp.style);
                var ts = t.type.code;
                if (sp.style.bold) ts.weight = .bold;
                try x.text(lx, ly, s, ts, if (sp.style.dim) col.withAlpha(140) else col);
                lx += x.width(s, ts);
            }
        }
    }
}

fn ansi(s: kit.ai.terminal.Style) kit.Color {
    const h = kit.Color.hex;
    return switch (s.fg) {
        .default, .white, .bright_white => h(0xe4e4e7),
        .red, .bright_red => h(0xf87171),
        .green, .bright_green => h(0x4ade80),
        .yellow, .bright_yellow => h(0xfacc15),
        .blue, .bright_blue => h(0x60a5fa),
        .magenta, .bright_magenta => h(0xc084fc),
        .cyan, .bright_cyan => h(0x22d3ee),
        .black, .bright_black => h(0x71717a),
    };
}

fn approxMeasure(_: ?*const anyopaque, s: []const u8, size: f32) f32 {
    return kit.render.display_list.approxTextWidth(s, size, false);
}
