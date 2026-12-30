//! Native component explorer for the Zevui UI kit: sidebar with live search and 9 categories, header
//! with theme (7) / accent (6) / density switches, and every one of the 86 components rendered live
//! through its DVUI adapter. Pure frame code (no App wiring), so the offline contract can run it.
//! State is caller-owned; dynamic models (Data Table, File Tree, Chat) use the allocator passed to
//! `State.init` and are released by `deinit`.
const std = @import("std");
const dvui = @import("dvui");
const zevui = @import("zevui");
const kit = zevui.ui.kit;
const ad = zevui.ui.kit_dvui;
const ui = ad.ui;
const Tokens = kit.Tokens;
const Color = kit.Color;

const wbm = @import("workbench.zig");
const wbv = @import("workbench_view.zig");

pub const Category = enum { overview, actions, forms, data, calendar, layout, overlays, feedback, ai, workbench };
const cat_titles = [_][]const u8{ "Overview", "Actions", "Forms & Inputs", "Data Table & Charts", "Calendar & Date", "Layout & Navigation", "Overlays & Menus", "Feedback", "AI Elements", "Workbench" };
/// Number of pages per category (each page fits a 1120x760 window without scrolling).
const cat_pages = [_]u8{ 1, 1, 3, 4, 1, 3, 3, 2, 5, 1 };

pub const Entry = struct { name: []const u8, cat: Category, page: u8 };
/// Every unique component and where it is shown (86 entries; Message is shared with AI Elements).
pub const catalog = [_]Entry{
    .{ .name = "Button", .cat = .actions, .page = 0 },         .{ .name = "Button Group", .cat = .actions, .page = 0 },
    .{ .name = "Toggle", .cat = .actions, .page = 0 },         .{ .name = "Toggle Group", .cat = .actions, .page = 0 },
    .{ .name = "Kbd", .cat = .actions, .page = 0 },            .{ .name = "Input", .cat = .forms, .page = 0 },
    .{ .name = "Textarea", .cat = .forms, .page = 0 },         .{ .name = "Input Group", .cat = .forms, .page = 0 },
    .{ .name = "Input OTP", .cat = .forms, .page = 0 },        .{ .name = "Label", .cat = .forms, .page = 0 },
    .{ .name = "Field", .cat = .forms, .page = 1 },            .{ .name = "Checkbox", .cat = .forms, .page = 1 },
    .{ .name = "Switch", .cat = .forms, .page = 1 },           .{ .name = "Radio Group", .cat = .forms, .page = 1 },
    .{ .name = "Slider", .cat = .forms, .page = 1 },           .{ .name = "Select", .cat = .forms, .page = 2 },
    .{ .name = "Native Select", .cat = .forms, .page = 2 },    .{ .name = "Combobox", .cat = .forms, .page = 2 },
    .{ .name = "Questionnaire", .cat = .forms, .page = 2 },    .{ .name = "Date Picker", .cat = .calendar, .page = 0 },
    .{ .name = "Calendar", .cat = .calendar, .page = 0 },      .{ .name = "Data Table", .cat = .data, .page = 0 },
    .{ .name = "Table", .cat = .data, .page = 1 },             .{ .name = "Chart", .cat = .data, .page = 1 },
    .{ .name = "Badge", .cat = .data, .page = 2 },             .{ .name = "Avatar", .cat = .data, .page = 2 },
    .{ .name = "Item", .cat = .data, .page = 2 },              .{ .name = "Typography", .cat = .data, .page = 2 },
    .{ .name = "Attachment", .cat = .data, .page = 2 },        .{ .name = "Marker", .cat = .data, .page = 2 },
    .{ .name = "Code Block", .cat = .data, .page = 3 },        .{ .name = "Bubble", .cat = .data, .page = 3 },
    .{ .name = "Message", .cat = .data, .page = 3 },           .{ .name = "Message Scroller", .cat = .data, .page = 3 },
    .{ .name = "Trace", .cat = .data, .page = 3 },             .{ .name = "Card", .cat = .layout, .page = 0 },
    .{ .name = "Separator", .cat = .layout, .page = 0 },       .{ .name = "Aspect Ratio", .cat = .layout, .page = 0 },
    .{ .name = "Collapsible", .cat = .layout, .page = 0 },     .{ .name = "Accordion", .cat = .layout, .page = 0 },
    .{ .name = "Tabs", .cat = .layout, .page = 1 },            .{ .name = "Breadcrumb", .cat = .layout, .page = 1 },
    .{ .name = "Pagination", .cat = .layout, .page = 1 },      .{ .name = "Menubar", .cat = .layout, .page = 1 },
    .{ .name = "Navigation Menu", .cat = .layout, .page = 1 }, .{ .name = "Sidebar", .cat = .layout, .page = 2 },
    .{ .name = "Scroll Area", .cat = .layout, .page = 2 },     .{ .name = "Resizable", .cat = .layout, .page = 2 },
    .{ .name = "Carousel", .cat = .layout, .page = 2 },        .{ .name = "Direction", .cat = .layout, .page = 2 },
    .{ .name = "Dialog", .cat = .overlays, .page = 0 },        .{ .name = "Alert Dialog", .cat = .overlays, .page = 0 },
    .{ .name = "Sheet", .cat = .overlays, .page = 0 },         .{ .name = "Drawer", .cat = .overlays, .page = 0 },
    .{ .name = "Popover", .cat = .overlays, .page = 1 },       .{ .name = "Tooltip", .cat = .overlays, .page = 1 },
    .{ .name = "Hover Card", .cat = .overlays, .page = 1 },    .{ .name = "Dropdown Menu", .cat = .overlays, .page = 1 },
    .{ .name = "Context Menu", .cat = .overlays, .page = 1 },  .{ .name = "Command", .cat = .overlays, .page = 2 },
    .{ .name = "Alert", .cat = .feedback, .page = 0 },         .{ .name = "Toast", .cat = .feedback, .page = 0 },
    .{ .name = "Progress", .cat = .feedback, .page = 1 },      .{ .name = "Skeleton", .cat = .feedback, .page = 1 },
    .{ .name = "Spinner", .cat = .feedback, .page = 1 },       .{ .name = "Empty", .cat = .feedback, .page = 1 },
    .{ .name = "Chat", .cat = .ai, .page = 0 },                .{ .name = "Prompt Input", .cat = .ai, .page = 0 },
    .{ .name = "Suggestion", .cat = .ai, .page = 0 },          .{ .name = "Model Selector", .cat = .ai, .page = 1 },
    .{ .name = "Context", .cat = .ai, .page = 1 },             .{ .name = "Inline Citation", .cat = .ai, .page = 1 },
    .{ .name = "Sources", .cat = .ai, .page = 1 },             .{ .name = "Chain of Thought", .cat = .ai, .page = 2 },
    .{ .name = "Reasoning", .cat = .ai, .page = 2 },           .{ .name = "Plan", .cat = .ai, .page = 2 },
    .{ .name = "Task", .cat = .ai, .page = 2 },                .{ .name = "Tool", .cat = .ai, .page = 3 },
    .{ .name = "Subagent", .cat = .ai, .page = 3 },            .{ .name = "Confirmation", .cat = .ai, .page = 3 },
    .{ .name = "Checkpoint", .cat = .ai, .page = 3 },          .{ .name = "Queue", .cat = .ai, .page = 4 },
    .{ .name = "Terminal", .cat = .ai, .page = 4 },            .{ .name = "Test Results", .cat = .ai, .page = 4 },
    .{ .name = "Stack Trace", .cat = .ai, .page = 4 },         .{ .name = "File Tree", .cat = .ai, .page = 4 },
};

// ------------------------------------------------------------------ demo data
const Person = struct { name: []const u8, email: []const u8, role: []const u8, status: []const u8, amount: u32 };
const people_names = [_][]const u8{ "Ada Lovelace", "Grace Hopper", "Alan Turing", "Edsger Dijkstra", "Barbara Liskov", "Donald Knuth", "Margaret Hamilton", "Ken Thompson", "Radia Perlman", "Linus Torvalds", "Frances Allen", "John Backus" };
const roles = [_][]const u8{ "Admin", "Editor", "Viewer", "Owner" };
const statuses = [_][]const u8{ "active", "pending", "suspended" };
fn makePeople() [48]Person {
    var out: [48]Person = undefined;
    for (&out, 0..) |*p, i| p.* = .{ .name = people_names[i % people_names.len], .email = "user@example.com", .role = roles[(i * 7) % roles.len], .status = statuses[(i * 5) % statuses.len], .amount = @intCast(120 + (i * 7919) % 4800) };
    return out;
}
const people = makePeople();
const PersonTable = kit.data_display.data_table.DataTable(Person);
fn colName(r: *const Person, _: []u8) []const u8 {
    return r.name;
}
fn colRole(r: *const Person, _: []u8) []const u8 {
    return r.role;
}
fn colStatus(r: *const Person, _: []u8) []const u8 {
    return r.status;
}
fn colAmount(r: *const Person, buf: []u8) []const u8 {
    return std.fmt.bufPrint(buf, "${d}.00", .{r.amount}) catch "";
}
fn cmpAmount(a: *const Person, b: *const Person) std.math.Order {
    return std.math.order(a.amount, b.amount);
}
const person_columns = [_]PersonTable.Column{
    .{ .id = "name", .header = "Name", .text = colName, .hideable = false, .layout = .{ .header = "Name", .min = 150 } },
    .{ .id = "role", .header = "Role", .text = colRole, .layout = .{ .header = "Role", .min = 80 } },
    .{ .id = "status", .header = "Status", .text = colStatus, .layout = .{ .header = "Status", .min = 90 } },
    .{ .id = "amount", .header = "Amount", .text = colAmount, .compare = cmpAmount, .layout = .{ .header = "Amount", .min = 90 } },
};
const tree_nodes = [_]kit.primitives.tree.Node{
    .{ .label = "src", .depth = 0, .branch = true },
    .{ .label = "components", .depth = 1, .branch = true },
    .{ .label = "button.zig", .depth = 2 },
    .{ .label = "dialog.zig", .depth = 2 },
    .{ .label = "root.zig", .depth = 1 },
    .{ .label = "assets", .depth = 0, .branch = true },
    .{ .label = "logo.png", .depth = 1 },
    .{ .label = "build.zig", .depth = 0 },
    .{ .label = "README.md", .depth = 0 },
};
const tree_changes = [_]kit.ai.file_tree.Change{ .none, .modified, .added, .modified, .none, .none, .none, .none, .deleted };
const command_entries = [_]kit.navigation.command.Entry{
    .{ .label = "New file", .group = "File", .shortcut = "ctrl+n" },
    .{ .label = "Open folder", .group = "File", .shortcut = "ctrl+o" },
    .{ .label = "Toggle theme", .group = "View", .keywords = "dark light" },
    .{ .label = "Toggle sidebar", .group = "View", .shortcut = "ctrl+b" },
    .{ .label = "Run tests", .group = "Build", .shortcut = "ctrl+shift+t" },
    .{ .label = "Format document", .group = "Edit", .disabled = true },
};
const models = [_]kit.ai.model_selector.Model{
    .{ .id = "opus", .name = "Opus", .provider = "Anthropic", .context = 200_000, .caps = .{ .vision = true, .tools = true, .reasoning = true } },
    .{ .id = "gpt", .name = "GPT", .provider = "OpenAI", .context = 128_000, .caps = .{ .tools = true } },
    .{ .id = "local", .name = "Llama 3", .provider = "Local", .context = 8_192, .local = true },
};
const menu_items = [_]kit.primitives.menu.Item{
    .{ .label = "Profile", .shortcut = "ctrl+p" },
    .{ .label = "Settings" },
    .{ .kind = .separator },
    .{ .kind = .checkbox, .label = "Show status bar" },
    .{ .kind = .radio, .label = "Compact", .group = 1 },
    .{ .kind = .radio, .label = "Comfortable", .group = 1 },
    .{ .kind = .separator },
    .{ .label = "Disabled action", .disabled = true },
    .{ .label = "Delete account", .destructive = true },
};
const file_menu = [_]kit.primitives.menu.Item{ .{ .label = "New Tab", .shortcut = "ctrl+t" }, .{ .label = "Open...", .shortcut = "ctrl+o" }, .{ .kind = .separator }, .{ .label = "Print", .shortcut = "ctrl+p" } };
const view_menu = [_]kit.primitives.menu.Item{ .{ .kind = .checkbox, .label = "Show bookmarks" }, .{ .kind = .checkbox, .label = "Show full URLs" }, .{ .kind = .separator }, .{ .label = "Reload", .shortcut = "ctrl+r" } };
const help_menu = [_]kit.primitives.menu.Item{ .{ .label = "Documentation" }, .{ .label = "About Zevui" } };
const spans = [_]kit.data_display.trace.Span{
    .{ .name = "POST /api/chat", .start_us = 0, .dur_us = 840_000, .depth = 0 },
    .{ .name = "auth.verify", .start_us = 10_000, .dur_us = 40_000, .depth = 1 },
    .{ .name = "llm.generate", .start_us = 60_000, .dur_us = 690_000, .depth = 1, .status = .running },
    .{ .name = "tool.search", .start_us = 120_000, .dur_us = 210_000, .depth = 2 },
    .{ .name = "db.write", .start_us = 760_000, .dur_us = 60_000, .depth = 1, .status = .@"error" },
};
const sources_list = [_]kit.ai.inline_citation.Source{
    .{ .title = "shadcn/ui documentation", .url = "https://ui.shadcn.com/docs", .snippet = "Beautifully designed components." },
    .{ .title = "DVUI repository", .url = "https://github.com/david-vanderson/dvui", .snippet = "Immediate-mode GUI for Zig." },
    .{ .title = "Zig language reference", .url = "https://ziglang.org/documentation", .snippet = "Zig 0.17.1 docs." },
};
const plan_steps = [_]kit.ai.plan.Step{ .{ .title = "Audit repository", .status = .done }, .{ .title = "Add MOWA themes", .status = .done }, .{ .title = "Write DVUI adapters", .status = .in_progress, .note = "86/86" }, .{ .title = "Publish patch", .status = .todo } };
const cot_steps = [_]kit.ai.chain_of_thought.Step{ .{ .label = "Searched the registry", .status = .complete, .results = &.{ "button", "dialog" } }, .{ .label = "Compared adapter coverage", .status = .active, .detail = "Summary supplied by the app" }, .{ .label = "Draft answer", .status = .pending } };
const task_items = [_]kit.ai.task.Item{ .{ .text = "Read framework/build.zig", .status = .done, .file = "build.zig" }, .{ .text = "Patch tokens.zig", .status = .running, .file = "tokens.zig" }, .{ .text = "Run gates", .status = .pending } };
const test_suites = [_]kit.ai.test_results.Suite{
    .{ .name = "kit/core", .tests = &.{ .{ .name = "tokens contrast", .status = .passed, .duration_ms = 3 }, .{ .name = "bridge mapping", .status = .passed, .duration_ms = 1 } } },
    .{ .name = "kit/dvui", .tests = &.{ .{ .name = "no duplicate ids", .status = .passed, .duration_ms = 42 }, .{ .name = "rtl glyph shaping", .status = .skipped }, .{ .name = "gravity in vertical", .status = .failed, .duration_ms = 5, .err = "expected 0, found 1" } } },
};
const stack_text =
    \\panic: index out of bounds: index 7, len 6
    \\src/ui/kit/dvui/data.zig:212:31: 0x10d2 in tableRow (gallery)
    \\src/ui/kit/dvui/data.zig:201:17: 0x10a0 in table (gallery)
    \\lib/std/start.zig:660:37: 0x1002 in callMain (std)
;
const questions = [_]kit.forms.questionnaire.Question{
    .{ .prompt = "How do you build desktop UIs today?", .kind = .single, .options = &.{ "Web stack", "Native toolkit", "Immediate mode" } },
    .{ .prompt = "Which themes do you use?", .kind = .multiple, .options = &.{ "Dark", "Light", "High contrast" } },
    .{ .prompt = "Rate the kit", .kind = .rating, .max_rating = 5 },
    .{ .prompt = "Anything else?", .kind = .text, .required = false },
};
const chart_labels = [_][]const u8{ "Jan", "Feb", "Mar", "Apr", "May", "Jun" };
const chart_series = [_]kit.data_display.chart.Series{
    .{ .name = "Desktop", .values = &.{ 186, 305, 237, 73, 209, 214 }, .color_index = 0 },
    .{ .name = "Mobile", .values = &.{ 80, 200, 120, 190, 130, 140 }, .color_index = 1 },
};
const pie_series = [_]kit.data_display.chart.Series{.{ .name = "Browsers", .values = &.{ 275, 200, 187, 173, 90 } }};
const pie_labels = [_][]const u8{ "Chrome", "Safari", "Firefox", "Edge", "Other" };
const replies = [_][]const u8{ "Every ", "component ", "now ", "has ", "a ", "native ", "DVUI ", "adapter." };

// ------------------------------------------------------------------ state
pub const State = struct {
    ready: bool = false,
    gpa: std.mem.Allocator = undefined,
    appearance: kit.tokens.Appearance = .{ .theme = .mowa_obsidian },
    category: Category = .overview,
    page: u8 = 0,
    search: [64:0]u8 = @splat(0),
    frame_ms: u64 = 0,
    sidebar: kit.navigation.sidebar.State = .{},
    // actions
    clicks: u32 = 0,
    group_active: ?usize = 1,
    bold: kit.actions.toggle.State = .{},
    fmt: kit.actions.toggle_group.State = .{ .pressed = 1 },
    align_: kit.actions.toggle_group.State = .{ .pressed = 1 },
    // forms
    name: kit.forms.input.State(64) = .{},
    name_edit: [64:0]u8 = @splat(0),
    pwd: kit.forms.input.State(64) = .{},
    pwd_edit: [64:0]u8 = @splat(0),
    qty: kit.forms.input.State(16) = .{},
    qty_edit: [16:0]u8 = @splat(0),
    bio: kit.forms.textarea.State(512) = .{},
    bio_edit: [512:0]u8 = @splat(0),
    url_edit: [128:0]u8 = @splat(0),
    otp: kit.forms.input_otp.Otp(6) = .{ .groups = &.{3} },
    otp_edit: [16:0]u8 = @splat(0),
    email_edit: [64:0]u8 = @splat(0),
    email_field: kit.forms.field.State = .{},
    terms: kit.forms.checkbox.Value = .unchecked,
    all: kit.forms.checkbox.Value = .indeterminate,
    notif: kit.forms.@"switch".State = .{ .on = true },
    airplane: kit.forms.@"switch".State = .{},
    plan: kit.forms.radio_group.State = .{ .selected = 1 },
    volume: kit.forms.slider.State(1) = .{ .values = .{40} },
    fruit: kit.forms.select.State = .{},
    country: kit.forms.native_select.State = .{},
    framework: kit.forms.combobox.Combobox(16) = .{},
    framework_edit: [64:0]u8 = @splat(0),
    quiz: kit.forms.questionnaire.State(4) = .{},
    quiz_edit: [128:0]u8 = @splat(0),
    // calendar
    cal: kit.data_display.calendar.State = kit.data_display.calendar.State.init(.{ .year = 2026, .month = 12, .day = 26 }),
    range: kit.data_display.calendar.State = kit.data_display.calendar.State.init(.{ .year = 2026, .month = 12, .day = 26 }),
    picker: kit.forms.date_picker.State = kit.forms.date_picker.State.init(.{ .year = 2026, .month = 12, .day = 26 }),
    // data
    table: PersonTable = undefined,
    table_filter: [64:0]u8 = @splat(0),
    chart_kind: kit.navigation.tabs.State = .{},
    copy: kit.data_display.code_block.Copy = .{},
    collapsed: [spans.len]bool = @splat(false),
    scroller: kit.data_display.message_scroller.State = .{},
    // layout
    collapsible: kit.layout.collapsible.State = .{},
    faq: kit.layout.accordion.Accordion(3) = .{},
    tabs: kit.navigation.tabs.State = .{},
    line_tabs: kit.navigation.tabs.State = .{},
    pager: kit.navigation.pagination.State = .{ .total = 240, .page_size = 10, .page = 4 },
    menubar: kit.navigation.menubar.State = .{},
    menu_checked: [3][4]bool = @splat(@splat(false)),
    navmenu: kit.navigation.navigation_menu.State = .{},
    demo_side: kit.navigation.sidebar.State = .{},
    split: kit.layout.resizable.Group(2) = kit.layout.resizable.Group(2).init(.{ .{ .size = 40, .min = 20, .max = 80 }, .{ .size = 60, .min = 20, .max = 80 } }),
    carousel: kit.layout.carousel.State = .{},
    rtl: bool = false,
    // overlays
    dialog: kit.overlays.dialog.State = .{},
    dialog_name: [64:0]u8 = @splat(0),
    dialog_field: kit.forms.field.State = .{},
    alert_dialog: kit.overlays.alert_dialog.State = .{},
    alert_result: kit.overlays.alert_dialog.Result = .pending,
    sheet: kit.overlays.sheet.State = .{},
    drawer: kit.overlays.drawer.State = .{},
    popover: kit.overlays.popover.State = .{},
    hover: kit.overlays.hover_card.State = .{},
    dropdown: kit.overlays.dropdown_menu.State = .{},
    dropdown_checked: [menu_items.len]bool = @splat(false),
    context: kit.overlays.context_menu.State = .{},
    context_checked: [menu_items.len]bool = @splat(false),
    command: kit.navigation.command.Command(16) = .{},
    command_edit: [64:0]u8 = @splat(0),
    command_last: ?u32 = null,
    // feedback
    alert: kit.feedback.alert.State = .{},
    toasts: kit.feedback.toast.Toaster(6) = .{},
    progress: kit.feedback.progress.State = .{ .value = 0.62 },
    loading: kit.feedback.progress.State = .{ .value = null },
    // ai
    chat: kit.ai.chat.Chat = .{},
    prompt: kit.ai.prompt_input.PromptInput(512) = .{},
    prompt_edit: [512:0]u8 = @splat(0),
    suggest: kit.ai.suggestion.State = .{},
    reply_i: usize = 0,
    selector: kit.ai.model_selector.Selector(8) = .{},
    selector_open: bool = false,
    selector_edit: [64:0]u8 = @splat(0),
    sources: kit.ai.sources.State = .{},
    cite: kit.ai.inline_citation.State = .{},
    cot: kit.ai.chain_of_thought.State = .{},
    reasoning: kit.ai.reasoning.State = .{},
    plan_s: kit.ai.plan.State = .{},
    task: kit.ai.task.State = .{},
    tool_view: kit.ai.tool.View = .{},
    sub: kit.ai.subagent.State = .{},
    confirm: kit.ai.confirmation.Request = .{ .tool = "shell.exec", .summary = "Run `zig build test` in the repository", .risk = .medium },
    policy: kit.ai.confirmation.Policy = .{},
    checkpoints: kit.ai.checkpoint.List(4) = .{},
    queue: kit.ai.queue.Queue(8) = .{},
    term: kit.ai.terminal.Buffer(64, 160) = .{},
    test_filter: ?kit.ai.test_results.Status = null,
    show_internal: bool = false,
    files: kit.ai.file_tree.FileTree = undefined,
    wb: wbm.Workbench = .{},

    pub fn init(s: *State, gpa: std.mem.Allocator) !void {
        s.gpa = gpa;
        s.table = try PersonTable.init(gpa, &people, &person_columns);
        errdefer s.table.deinit(gpa);
        s.files = try kit.ai.file_tree.FileTree.init(gpa, &tree_nodes);
        s.files.changes = &tree_changes;
        s.files.t.setExpanded(0, true);
        s.files.t.setExpanded(1, true);
        s.checkpoints.create("Before refactor", 4, 0);
        s.checkpoints.create("Tokens updated", 9, 0);
        _ = s.queue.push("Review MOWA palette", 0) catch {};
        _ = s.queue.push("Wire Data Table filters", 0) catch {};
        _ = s.queue.push("Ship patch", 1) catch {};
        s.term.write("$ zig build test\n\x1b[32mAll 130 tests passed.\x1b[0m\n$ zevui doctor\n\x1b[33mwarning:\x1b[0m 1 file modified locally\n");
        s.reasoning.begin(0);
        try s.wb.init(gpa);
        s.ready = true;
    }
    pub fn deinit(s: *State) void {
        if (!s.ready) return;
        s.table.deinit(s.gpa);
        s.files.deinit(s.gpa);
        s.chat.deinit(s.gpa);
        s.scroller.deinit(s.gpa);
        s.wb.deinit();
        s.ready = false;
    }
};

pub fn theme(s: *const State) dvui.Theme {
    return if (s.appearance.theme.isLight()) dvui.Theme.builtin.adwaita_light else dvui.Theme.builtin.adwaita_dark;
}

pub fn draw(s: *State) !void {
    s.frame_ms +%= 16;
    s.wb.appearance = s.appearance;
    s.wb.tick(16);
    defer s.appearance = s.wb.appearance;
    const t = s.wb.tokens(zevui.iconProvider());
    var root = ui.col(@src(), &t, 0, .{ .expand = .both, .fill = t.colors.background, .pad = .{} });
    defer root.deinit();
    header(s, &t);
    var body = ui.row(@src(), &t, 1, .{ .expand = .both, .pad = .{} });
    defer body.deinit();
    sideNav(s, &t);
    var main = ui.col(@src(), &t, 2, .{ .expand = .both, .pad = ui.Pad.all(14) });
    defer main.deinit();
    // Modal layers replace the content area while open (page below is not interactive).
    if (try modalLayers(s, &t)) return;
    pageHeader(s, &t);
    switch (s.category) {
        .overview => overview(s, &t),
        .actions => actionsPage(s, &t),
        .forms => formsPage(s, &t),
        .data => try dataPage(s, &t),
        .calendar => calendarPage(s, &t),
        .layout => layoutPage(s, &t),
        .overlays => overlaysPage(s, &t),
        .feedback => feedbackPage(s, &t),
        .ai => try aiPage(s, &t),
        .workbench => try workbenchPage(s, &t),
    }
    ui.spacer(@src(), &t, 9, .vertical);
    var tr = ui.row(@src(), &t, 10, .{ .expand = .horizontal, .pad = .{} });
    defer tr.deinit();
    ui.spacer(@src(), &t, 0, .horizontal);
    _ = ad.feedback.toaster(@src(), &t, 1, &s.toasts, s.frame_ms);
}

fn header(s: *State, t: *const Tokens) void {
    var r = ui.row(@src(), t, 0, .{ .expand = .horizontal, .fill = t.colors.card, .border = t.colors.border, .bw = .{ .b = 1 }, .pad = ui.Pad.xy(14, 8) });
    defer r.deinit();
    ui.text(@src(), t, 0, "Zevui UI Kit", t.colors.foreground, .heading, true);
    ad.data.badge(@src(), t, 1, "86/86 DVUI", .secondary);
    ui.spacer(@src(), t, 2, .horizontal);
    ui.muted(@src(), t, 3, "Theme", true);
    if (ad.actions.button(@src(), t, 4, s.appearance.theme.label(), .{ .variant = .outline, .size = .sm }, true)) s.appearance.theme = nextTag(s.appearance.theme);
    ui.muted(@src(), t, 5, "Accent", true);
    if (ad.actions.button(@src(), t, 6, @tagName(s.appearance.accent), .{ .variant = .outline, .size = .sm }, true)) s.appearance.accent = nextTag(s.appearance.accent);
    if (ad.actions.button(@src(), t, 7, if (s.appearance.density == .compact) "Compact" else "Comfortable", .{ .variant = .outline, .size = .sm }, true))
        s.appearance.density = if (s.appearance.density == .compact) .comfortable else .compact;
    s.wb.appearance = s.appearance;
    wbv.toolbar(&s.wb, t);
    s.appearance = s.wb.appearance;
}

fn workbenchPage(s: *State, t: *const Tokens) !void {
    s.page = @min(s.page, wbm.page_titles.len - 1);
    s.wb.page = @fromBackingInt(@intCast(s.page));
    switch (s.wb.page) {
        .icons => try wbv.iconsPage(&s.wb, t),
        .form => try wbv.formPage(&s.wb, t),
        .table => try wbv.tablePage(&s.wb, t),
        .charts => wbv.chartsPage(&s.wb, t),
        .ai => {
            var r = cols(t);
            defer r.deinit();
            {
                var c = colBox(@src(), t);
                defer c.deinit();
                var card = ad.navigation.card(@src(), t, 0, "Code & files", "code-block + file-tree with ZLucide icons", .{});
                defer card.deinit();
                ad.data.codeBlock(@src(), t, 0, "const zevui = @import(\"zevui\");\nconst icon = zevui.iconProvider();", .{ .lang = .zig, .title = "workbench.zig" }, &s.copy);
                _ = ad.data.fileTree(@src(), t, 1, &s.files);
            }
            var c = colBox(@src(), t);
            defer c.deinit();
            var card = ad.navigation.card(@src(), t, 1, "More AI elements", "chat, message-scroller, terminal, tool, plan and trace live under AI Elements", .{});
            defer card.deinit();
            if (ad.actions.button(@src(), t, 0, "Open AI Elements", .{ .variant = .outline }, false)) {
                s.category = .ai;
                s.page = 0;
            }
        },
    }
}

fn nextTag(v: anytype) @TypeOf(v) {
    const tags = std.meta.tags(@TypeOf(v));
    for (tags, 0..) |x, i| if (x == v) return tags[(i + 1) % tags.len];
    return v;
}
fn tagIndex(v: anytype) usize {
    for (std.meta.tags(@TypeOf(v)), 0..) |x, i| if (x == v) return i;
    return 0;
}
fn matches(name: []const u8, q: []const u8) bool {
    if (q.len == 0) return true;
    if (q.len > name.len) return false;
    var i: usize = 0;
    while (i + q.len <= name.len) : (i += 1) if (std.ascii.eqlIgnoreCase(name[i .. i + q.len], q)) return true;
    return false;
}
fn countIn(c: Category) usize {
    var n: usize = 0;
    for (catalog) |e| n += @intFromBool(e.cat == c);
    return n;
}
fn sideNav(s: *State, t: *const Tokens) void {
    var c = ui.col(@src(), t, 1, .{ .fill = t.colors.card, .border = t.colors.border, .bw = .{ .r = 1 }, .min_w = 220, .expand = .vertical, .pad = ui.Pad.all(10) });
    defer c.deinit();
    _ = ui.entry(@src(), t, 0, &s.search, .{ .placeholder = "Search components...", .width = 196 });
    const q = ui.sliceZ(&s.search);
    if (q.len > 0) {
        var shown: usize = 0;
        for (catalog, 0..) |e, i| if (matches(e.name, q)) {
            if (ui.ghost(@src(), t, 100 + i, e.name, t.colors.foreground, false)) {
                s.category = e.cat;
                s.page = e.page;
            }
            shown += 1;
        };
        if (shown == 0) ui.muted(@src(), t, 1, "No components found.", false);
        return;
    }
    for (cat_titles, 0..) |title, i| {
        const cat: Category = @fromBackingInt(@intCast(i));
        if (cat == .workbench) continue;
        const active = s.category == cat;
        var r = ui.row(@src(), t, 10 + i, .{ .expand = .horizontal, .fill = if (active) t.colors.accent else null, .radius = t.radius.md, .pad = ui.Pad.xy(2, 0) });
        defer r.deinit();
        if (ui.ghost(@src(), t, 0, title, if (active) t.colors.accent_foreground else t.colors.foreground, true)) {
            s.category = cat;
            s.page = 0;
        }
        ui.spacer(@src(), t, 1, .horizontal);
        if (cat != .overview) {
            var nb: [8]u8 = undefined;
            ui.muted(@src(), t, 2, ui.fmt(&nb, "{d}", .{countIn(cat)}), true);
        }
    }
    ui.hline(@src(), t, 30, t.colors.border);
    if (wbv.sidebar(&s.wb, t, s.category == .workbench)) {
        s.category = .workbench;
        s.page = @backingInt(s.wb.page);
    }
}
fn pageHeader(s: *State, t: *const Tokens) void {
    var r = ui.row(@src(), t, 3, .{ .expand = .horizontal, .margin = .{ .b = 8 } });
    defer r.deinit();
    ui.text(@src(), t, 0, cat_titles[tagIndex(s.category)], t.colors.foreground, .title, true);
    ui.spacer(@src(), t, 1, .horizontal);
    const pages = cat_pages[tagIndex(s.category)];
    if (pages > 1) for (0..pages) |p| {
        var nb: [12]u8 = undefined;
        if (ui.button(@src(), t, 10 + p, ui.fmt(&nb, "Part {d}", .{p + 1}), .{ .fill = if (s.page == p) t.colors.secondary else null, .text = t.colors.foreground, .border = t.colors.border, .radius = t.radius.md, .pad = ui.Pad.xy(10, 3) })) s.page = @intCast(p);
    };
}
fn cols(t: *const Tokens) ui.Box {
    return ui.row(@src(), t, 4, .{ .expand = .horizontal, .pad = .{} });
}
fn colBox(src: std.builtin.SourceLocation, t: *const Tokens) ui.Box {
    return ui.col(src, t, 0, .{ .min_w = 420, .pad = .{}, .margin = .{ .r = 8 } });
}

// ------------------------------------------------------------------ pages
fn overview(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    {
        var c = colBox(@src(), t);
        defer c.deinit();
        var card = ad.navigation.card(@src(), t, 0, "86 native components", "66 general components + 21 AI Elements (Message is shared). Every one renders through a DVUI adapter bound to a tested pure-Zig model.", .{});
        defer card.deinit();
        for (cat_titles[1..], 1..) |title, i| {
            var row = ui.row(@src(), t, i, .{ .expand = .horizontal });
            defer row.deinit();
            if (ui.ghost(@src(), t, 0, title, t.colors.foreground, true)) s.category = @fromBackingInt(@intCast(i));
            ui.spacer(@src(), t, 1, .horizontal);
            var nb: [16]u8 = undefined;
            ad.data.badge(@src(), t, 2, ui.fmt(&nb, "{d}", .{countIn(@fromBackingInt(@intCast(i)))}), .outline);
        }
    }
    {
        var c = colBox(@src(), t);
        defer c.deinit();
        var card = ad.navigation.card(@src(), t, 1, "Design system", "Semantic tokens (background ... chart-5, success/warning/error/info) resolved once per appearance.", .{});
        defer card.deinit();
        const swatches = [_]Color{ t.colors.background, t.colors.card, t.colors.popover, t.colors.muted, t.colors.border, t.colors.primary, t.colors.success, t.colors.warning, t.colors.@"error", t.colors.info };
        var sw = ui.row(@src(), t, 0, .{});
        for (swatches, 0..) |c2, i| ui.rect(@src(), t, i, .{ .fill = c2, .border = t.colors.border, .radius = 4, .min_w = 28, .min_h = 28, .margin = .{ .r = 4 }, .in_row = true });
        sw.deinit();
        var ch = ui.row(@src(), t, 1, .{ .margin = .{ .t = 6 } });
        for (t.colors.chart, 0..) |c2, i| ui.rect(@src(), t, i, .{ .fill = c2, .radius = 4, .min_w = 28, .min_h = 12, .margin = .{ .r = 4 }, .in_row = true });
        ch.deinit();
        ad.data.typography(@src(), t, 2, .muted, "Switch theme, accent and density in the header: every component updates.");
    }
}

fn actionsPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    {
        var c = colBox(@src(), t);
        defer c.deinit();
        var card = ad.navigation.card(@src(), t, 0, "Button", "Variants, sizes, loading and disabled", .{});
        defer card.deinit();
        {
            var row = ui.row(@src(), t, 0, .{});
            defer row.deinit();
            inline for (std.meta.tags(kit.style.Variant), 0..) |v, i| if (ad.actions.button(@src(), t, i, @tagName(v), .{ .variant = v }, true)) {
                s.clicks += 1;
            };
        }
        {
            var row = ui.row(@src(), t, 1, .{});
            defer row.deinit();
            _ = ad.actions.button(@src(), t, 0, "Small", .{ .size = .sm }, true);
            _ = ad.actions.button(@src(), t, 1, "Large", .{ .size = .lg }, true);
            _ = ad.actions.button(@src(), t, 2, "+", .{ .size = .icon, .aria_label = "Add" }, true);
            _ = ad.actions.button(@src(), t, 3, "Saving", .{ .loading = true }, true);
            _ = ad.actions.button(@src(), t, 4, "Disabled", .{ .disabled = true }, true);
        }
        _ = ad.actions.button(@src(), t, 2, "Full width", .{ .full_width = true, .variant = .secondary }, false);
        var cb: [24]u8 = undefined;
        ui.muted(@src(), t, 3, ui.fmt(&cb, "Clicks: {d}", .{s.clicks}), false);
    }
    {
        var c = colBox(@src(), t);
        defer c.deinit();
        {
            var card = ad.navigation.card(@src(), t, 1, "Button Group", "Attached buttons sharing hairlines", .{});
            defer card.deinit();
            if (ad.actions.buttonGroup(@src(), t, 0, &.{ "Day", "Week", "Month" }, s.group_active, .{ .size = .sm })) |i| s.group_active = i;
        }
        {
            var card = ad.navigation.card(@src(), t, 2, "Toggle / Toggle Group", "Stateful pressed buttons; single and multiple", .{});
            defer card.deinit();
            _ = ad.actions.toggle(@src(), t, 0, &s.bold, "Bold", .{ .variant = .outline });
            _ = ad.actions.toggleGroup(@src(), t, 1, &s.fmt, .multiple, &.{ "B", "I", "U" }, null);
            _ = ad.actions.toggleGroup(@src(), t, 2, &s.align_, .single, &.{ "Left", "Center", "Right", "Justify" }, &.{ false, false, false, true });
        }
        {
            var card = ad.navigation.card(@src(), t, 3, "Kbd", "Platform-aware shortcut chips", .{});
            defer card.deinit();
            var row = ui.row(@src(), t, 0, .{});
            defer row.deinit();
            ad.actions.kbd(@src(), t, 0, "ctrl+k", .windows);
            ad.actions.kbd(@src(), t, 1, "ctrl+shift+p", .linux);
            ad.actions.kbd(@src(), t, 2, "meta+k", .macos);
        }
    }
}

fn formsPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    var a = colBox(@src(), t);
    switch (s.page) {
        0 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Input", "Text, password (reveal), number stepper, disabled", .{});
                defer card.deinit();
                ad.inputs.label(@src(), t, 0, .{ .text = "Name", .required = true }, false);
                _ = ad.inputs.input(@src(), t, 1, &s.name_edit, &s.name, .{ .placeholder = "Ada Lovelace", .clearable = true }, false);
                ad.inputs.label(@src(), t, 2, .{ .text = "Password" }, false);
                _ = ad.inputs.input(@src(), t, 3, &s.pwd_edit, &s.pwd, .{ .type = .password, .placeholder = "Secret" }, false);
                ad.inputs.label(@src(), t, 4, .{ .text = "Quantity", .optional_hint = true }, false);
                _ = ad.inputs.input(@src(), t, 5, &s.qty_edit, &s.qty, .{ .type = .number, .min = 0, .max = 10 }, false);
                _ = ad.inputs.input(@src(), t, 6, &s.qty_edit, &s.qty, .{ .placeholder = "Disabled", .disabled = true }, false);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Label", "Required marker, optional hint, invalid and disabled tint", .{});
                defer card.deinit();
                ad.inputs.label(@src(), t, 0, .{ .text = "Email", .required = true }, true);
                ad.inputs.label(@src(), t, 1, .{ .text = "Disabled", .disabled = true }, false);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Textarea", "Auto-growing rows with a character counter", .{});
                defer card.deinit();
                _ = ad.inputs.textarea(@src(), t, 0, &s.bio_edit, &s.bio, .{ .min_rows = 3, .max_rows = 6, .max_chars = 280 }, 380);
            }
            {
                var card = ad.navigation.card(@src(), t, 3, "Input Group", "Prefix addon, trailing kbd and action", .{});
                defer card.deinit();
                if (ad.inputs.inputGroup(@src(), t, 0, &s.url_edit, &.{.{ .text = "https://" }}, &.{ .{ .kbd = "ctrl+enter" }, .{ .button = "Go" } }, "example.com", s.frame_ms))
                    _ = s.toasts.push(.{ .title = "Navigating", .description = ui.sliceZ(&s.url_edit), .kind = .info }, s.frame_ms);
            }
            {
                var card = ad.navigation.card(@src(), t, 4, "Input OTP", "6 slots in 2 groups; paste fills every slot", .{});
                defer card.deinit();
                _ = ad.inputs.inputOtp(@src(), t, 0, &s.otp_edit, &s.otp);
                if (s.otp.complete()) ad.data.badge(@src(), t, 1, "Code complete", .success);
            }
            return;
        },
        1 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Field", "Label + input + description + validation", .{});
                defer card.deinit();
                _ = ad.inputs.field(@src(), t, 0, &s.email_edit, &s.email_field, .{ .label = "Email", .required = true, .description = "We never share it.", .placeholder = "ada@example.com", .rules = &.{ .required, .email } });
                if (ad.actions.button(@src(), t, 1, "Validate", .{ .size = .sm }, false)) _ = s.email_field.submit(&.{ .required, .email }, ui.sliceZ(&s.email_edit));
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Checkbox", "Checked, indeterminate, disabled", .{});
                defer card.deinit();
                _ = ad.inputs.checkbox(@src(), t, 0, &s.terms, "Accept terms and conditions", "You agree to our Terms of Service.", false);
                _ = ad.inputs.checkbox(@src(), t, 1, &s.all, "Select all (indeterminate)", "", false);
                var dis: kit.forms.checkbox.Value = .checked;
                _ = ad.inputs.checkbox(@src(), t, 2, &dis, "Disabled", "", true);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Switch", "Pill track and sliding thumb", .{});
                defer card.deinit();
                _ = ad.inputs.switchControl(@src(), t, 0, &s.notif, "Email notifications", false);
                _ = ad.inputs.switchControl(@src(), t, 1, &s.airplane, "Airplane mode", false);
                var off: kit.forms.@"switch".State = .{};
                _ = ad.inputs.switchControl(@src(), t, 2, &off, "Disabled", true);
            }
            {
                var card = ad.navigation.card(@src(), t, 3, "Radio Group", "Ring + dot, disabled item", .{});
                defer card.deinit();
                _ = ad.inputs.radioGroup(@src(), t, 0, &s.plan, &.{ "Free", "Pro", "Enterprise (contact sales)" }, &.{ false, false, true });
            }
            {
                var card = ad.navigation.card(@src(), t, 4, "Slider", "Click the track or step with - / +", .{});
                defer card.deinit();
                _ = ad.inputs.slider(@src(), t, 0, &s.volume, .{ .min = 0, .max = 100, .step = 5 }, 260);
                var dis = kit.forms.slider.State(1){ .values = .{70} };
                _ = ad.inputs.slider(@src(), t, 1, &dis, .{ .disabled = true }, 260);
            }
            return;
        },
        else => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Select", "Grouped options with a disabled item", .{});
                defer card.deinit();
                _ = ad.inputs.select(@src(), t, 0, &s.fruit, &.{ .{ .label = "Apple", .group = "Fruits" }, .{ .label = "Banana", .group = "Fruits" }, .{ .label = "Carrot", .group = "Vegetables" }, .{ .label = "Durian", .group = "Vegetables", .disabled = true } }, "Select a fruit", 240);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Native Select", "Compact cycle selector", .{});
                defer card.deinit();
                _ = ad.inputs.nativeSelect(@src(), t, 0, &s.country, &.{ .{ .label = "Peru" }, .{ .label = "Chile" }, .{ .label = "Mexico" }, .{ .label = "Spain" } }, "Country");
            }
            {
                var card = ad.navigation.card(@src(), t, 2, "Combobox", "Fuzzy search inside the popup", .{});
                defer card.deinit();
                _ = ad.inputs.combobox(@src(), t, 0, &s.framework_edit, &s.framework, &.{ "Zig", "Rust", "Odin", "C", "Nim", "Go" }, "Select language", 240);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            var card = ad.navigation.card(@src(), t, 3, "Questionnaire", "Multi-step form with branching and validation", .{});
            defer card.deinit();
            _ = ad.inputs.questionnaire(@src(), t, 0, &s.quiz, &questions, &s.quiz_edit);
            return;
        },
    }
}

fn dataPage(s: *State, t: *const Tokens) !void {
    switch (s.page) {
        0 => {
            var card = ad.navigation.card(@src(), t, 0, "Data Table", "Sort (click headers), filter, select rows, toggle columns, paginate. Rows are laid out by DVUI's grid.", .{});
            defer card.deinit();
            try ad.data.dataTable(@src(), t, 0, &s.table, s.gpa, &s.table_filter, 330);
        },
        1 => {
            var r = cols(t);
            defer r.deinit();
            {
                var c = colBox(@src(), t);
                defer c.deinit();
                var card = ad.navigation.card(@src(), t, 0, "Chart", "Bar, line, area, pie and sparkline; hover for exact values", .{});
                defer card.deinit();
                _ = ad.navigation.tabs(@src(), t, 0, &s.chart_kind, &.{ "Bar", "Line", "Area", "Pie", "Spark" }, .line, null);
                const kind: ad.data.ChartKind = @fromBackingInt(@intCast(@min(s.chart_kind.active, 4)));
                if (kind == .pie)
                    ad.data.chart(@src(), t, 1, &pie_labels, &pie_series, .{ .kind = .pie, .width = 380 })
                else
                    ad.data.chart(@src(), t, 2, &chart_labels, &chart_series, .{ .kind = kind, .width = 340, .height = if (kind == .sparkline) 40 else 150 });
            }
            var c = colBox(@src(), t);
            defer c.deinit();
            var card = ad.navigation.card(@src(), t, 1, "Table", "Striped rows, right-aligned numbers, footer", .{});
            defer card.deinit();
            ad.data.table(@src(), t, 0, &.{ .{ .header = "Invoice" }, .{ .header = "Status" }, .{ .header = "Amount", .@"align" = .right } }, &.{ &.{ "INV001", "Paid", "$250.00" }, &.{ "INV002", "Pending", "$150.00" }, &.{ "INV003", "Unpaid", "$350.00" }, &.{ "INV004", "Paid", "$450.00" } }, .{ .footer = &.{ "Total", "", "$1,200.00" }, .width = 380 });
        },
        2 => {
            var r = cols(t);
            defer r.deinit();
            {
                var c = colBox(@src(), t);
                defer c.deinit();
                {
                    var card = ad.navigation.card(@src(), t, 0, "Badge / Avatar", "", .{});
                    defer card.deinit();
                    var row = ui.row(@src(), t, 0, .{});
                    inline for (std.meta.tags(ad.data.BadgeVariant), 0..) |v, i| ad.data.badge(@src(), t, i, @tagName(v), v);
                    row.deinit();
                    var row2 = ui.row(@src(), t, 1, .{ .margin = .{ .t = 6 } });
                    ad.data.badgeCount(@src(), t, 0, 128, 99);
                    ad.data.avatar(@src(), t, 1, .{ .name = "Jhoan Vergara", .presence = .online }, true);
                    ad.data.avatar(@src(), t, 2, .{ .name = "Ada Lovelace", .size = .lg, .presence = .busy }, true);
                    ad.data.avatar(@src(), t, 3, .{ .name = "Grace Hopper", .size = .sm }, true);
                    row2.deinit();
                }
                {
                    var card = ad.navigation.card(@src(), t, 1, "Item / Attachment", "", .{});
                    defer card.deinit();
                    if (ad.data.item(@src(), t, 0, .{ .title = "Grace Hopper", .subtitle = "grace@navy.mil", .avatar = "Grace Hopper", .badge = "Owner", .action = "Invite", .variant = .outline })) _ = s.toasts.push(.{ .title = "Invitation sent", .kind = .success }, s.frame_ms);
                    var row = ui.row(@src(), t, 1, .{ .margin = .{ .t = 6 } });
                    defer row.deinit();
                    _ = ad.data.attachment(@src(), t, 0, .{ .name = "report.pdf", .size = 284_000, .mime = "application/pdf" }, true);
                    _ = ad.data.attachment(@src(), t, 1, .{ .name = "data.csv", .size = 12_000, .status = .{ .uploading = 0.4 } }, true);
                }
            }
            var c = colBox(@src(), t);
            defer c.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Typography", "", .{});
                defer card.deinit();
                inline for (.{ .h1, .h3, .lead, .p, .muted, .code, .blockquote, .list_item }, 0..) |v, i| ad.data.typography(@src(), t, i, v, switch (v) {
                    .h1 => "The Joke Tax",
                    .h3 => "People stopped telling jokes",
                    .code => "zig build test",
                    .blockquote => "After all, everyone enjoys a good joke.",
                    else => "The king, seeing how much happier his subjects were...",
                });
            }
            var card = ad.navigation.card(@src(), t, 3, "Marker", "Highlighted search hits and status markers", .{});
            defer card.deinit();
            var rs = [_]kit.data_display.marker.Range{ .{ .start = 4, .end = 9 }, .{ .start = 23, .end = 28, .tone = .info } };
            ad.data.marked(@src(), t, 0, "The quick brown fox jumps over the lazy dog", &rs, 0);
            var row = ui.row(@src(), t, 1, .{});
            defer row.deinit();
            ad.data.markerDot(@src(), t, 0, "Online", .success);
            ad.data.markerDot(@src(), t, 1, "Degraded", .warning);
            ad.data.markerDot(@src(), t, 2, "Down", .destructive);
        },
        else => {
            var r = cols(t);
            defer r.deinit();
            {
                var c = colBox(@src(), t);
                defer c.deinit();
                {
                    var card = ad.navigation.card(@src(), t, 0, "Code Block", "Line numbers, highlight, tokens, copy", .{});
                    defer card.deinit();
                    ad.data.codeBlock(@src(), t, 0, "const std = @import(\"std\");\n// entry point\npub fn main() void {\n    std.debug.print(\"{d}\\n\", .{42});\n}", .{ .lang = .zig, .title = "main.zig", .highlight = &.{3} }, &s.copy);
                }
                var card = ad.navigation.card(@src(), t, 1, "Trace", "Nested spans, durations, collapse", .{});
                defer card.deinit();
                _ = ad.data.trace(@src(), t, 0, &spans, &s.collapsed, 150);
            }
            var c = colBox(@src(), t);
            defer c.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Bubble / Message", "", .{});
                defer card.deinit();
                ad.data.bubble(@src(), t, 0, "A plain bubble surface", .outline, .start);
                const p1 = [_]kit.data_display.message.Part{.{ .text = "Can you summarize the plan?" }};
                const p2 = [_]kit.data_display.message.Part{.{ .text = "Sure: tokens, adapters, gallery, patch." }};
                _ = ad.data.message(@src(), t, 1, .{ .id = 1, .role = .user, .parts = &p1, .author = "Jhoan" }, .{ .time = "10:24" });
                _ = ad.data.message(@src(), t, 2, .{ .id = 2, .role = .assistant, .parts = &p2, .author = "Zevui" }, .{ .time = "10:24" });
            }
            var card = ad.navigation.card(@src(), t, 3, "Message Scroller", "Windowed list with jump-to-latest", .{});
            defer card.deinit();
            if (s.scroller.prefix.items.len != 13) {
                const hs: [12]f32 = @splat(28);
                try s.scroller.setHeights(s.gpa, &hs, 4);
                s.scroller.jumpToLatest();
            }
            ad.data.messageScroller(@src(), t, 0, &s.scroller, 12, 140, t, scrollRow);
        },
    }
}
fn scrollRow(t: *const Tokens, i: usize) void {
    var b: [32]u8 = undefined;
    ad.data.bubble(@src(), t, i, ui.fmt(&b, "Message #{d}", .{i + 1}), .secondary, .start);
}

fn calendarPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    {
        var c = colBox(@src(), t);
        defer c.deinit();
        var card = ad.navigation.card(@src(), t, 0, "Calendar", "Single selection; today outlined; Sundays disabled", .{});
        defer card.deinit();
        _ = ad.data.calendar(@src(), t, 0, &s.cal, .{ .today = .{ .year = 2026, .month = 12, .day = 26 }, .disabled_weekdays = 0b0000001 });
    }
    var c = colBox(@src(), t);
    defer c.deinit();
    {
        var card = ad.navigation.card(@src(), t, 1, "Range calendar", "Pick two dates", .{});
        defer card.deinit();
        _ = ad.data.calendar(@src(), t, 0, &s.range, .{ .mode = .range, .today = .{ .year = 2026, .month = 12, .day = 26 } });
    }
    var card = ad.navigation.card(@src(), t, 2, "Date Picker", "Trigger + attached calendar", .{});
    defer card.deinit();
    _ = ad.inputs.datePicker(@src(), t, 0, &s.picker, .{ .today = .{ .year = 2026, .month = 12, .day = 26 } });
}

const SlideCtx = struct { t: *const Tokens };
fn slide(ctx: SlideCtx, i: usize) void {
    var b: [24]u8 = undefined;
    ad.data.typography(@src(), ctx.t, i, .h3, ui.fmt(&b, "Slide {d}", .{i + 1}));
    ui.muted(@src(), ctx.t, 100 + i, "Carousel content is drawn by the caller.", false);
}
fn panel(t: *const Tokens, i: usize) void {
    ui.text(@src(), t, i, if (i == 0) "Sidebar panel" else "Content panel", t.colors.foreground, .body, false);
    ui.muted(@src(), t, 10 + i, "Use < > to resize", false);
}
fn scrollItem(t: *const Tokens, i: usize) void {
    var b: [24]u8 = undefined;
    ui.text(@src(), t, i, ui.fmt(&b, "v1.2.0-beta.{d}", .{50 - i}), t.colors.foreground, .body, false);
}
fn dirItem(t: *const Tokens, i: usize) void {
    const words = [_][]const u8{ "One", "Two", "Three" };
    ad.data.badge(@src(), t, i, words[i], .outline);
}
fn layoutPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    var a = colBox(@src(), t);
    switch (s.page) {
        0 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Card", "Header, body, footer with hairline", .{ .has_footer = true });
                defer card.deinit();
                ui.muted(@src(), t, 0, "Deploy your new project in one click.", false);
                var f = ad.navigation.cardFooter(@src(), t, 1);
                defer f.deinit();
                _ = ad.actions.button(@src(), t, 0, "Cancel", .{ .variant = .outline }, true);
                ui.spacer(@src(), t, 1, .horizontal);
                _ = ad.actions.button(@src(), t, 2, "Deploy", .{}, true);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Separator / Aspect Ratio", "", .{});
                defer card.deinit();
                ui.text(@src(), t, 0, "Radix Primitives", t.colors.foreground, .body, false);
                ad.navigation.separator(@src(), t, 1, .{}, 0);
                var row = ui.row(@src(), t, 2, .{});
                ui.text(@src(), t, 0, "Blog", t.colors.foreground, .body, true);
                ad.navigation.separator(@src(), t, 1, .{ .orientation = .vertical }, 16);
                ui.text(@src(), t, 2, "Docs", t.colors.foreground, .body, true);
                row.deinit();
                var ar = ad.navigation.aspectRatio(@src(), t, 3, 240, 16.0 / 9.0, t.colors.muted);
                ui.muted(@src(), t, 0, "16 : 9", false);
                ar.deinit();
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Collapsible", "", .{});
                defer card.deinit();
                if (ad.navigation.collapsible(@src(), t, 0, &s.collapsible, "@peduarte starred 3 repositories")) {
                    ad.data.typography(@src(), t, 1, .code, "@radix-ui/primitives");
                    ad.data.typography(@src(), t, 2, .code, "@radix-ui/colors");
                }
            }
            var card = ad.navigation.card(@src(), t, 3, "Accordion", "Single mode, collapsible", .{});
            defer card.deinit();
            const qs = [_][]const u8{ "Is it accessible?", "Is it styled?", "Is it animated?" };
            const ans = [_][]const u8{ "Focus and keyboard follow DVUI's native behavior.", "Yes, from the shared semantic tokens.", "Disclosure progress is modeled; rendering is instant." };
            for (qs, 0..) |q, i| if (ad.navigation.accordionItem(@src(), t, i, &s.faq, i, q)) ui.muted(@src(), t, 10 + i, ans[i], false);
        },
        1 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Tabs", "Pill and line variants", .{});
                defer card.deinit();
                _ = ad.navigation.tabs(@src(), t, 0, &s.tabs, &.{ "Account", "Password", "Billing" }, .default, &.{ false, false, true });
                _ = ad.navigation.tabs(@src(), t, 1, &s.line_tabs, &.{ "Overview", "Analytics", "Reports" }, .line, null);
                ui.muted(@src(), t, 2, switch (s.tabs.active) {
                    0 => "Make changes to your account here.",
                    else => "Change your password here.",
                }, false);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Breadcrumb / Pagination", "", .{});
                defer card.deinit();
                _ = ad.navigation.breadcrumb(@src(), t, 0, &.{ "Home", "Projects", "Zevui", "Kit", "Navigation", "Pagination" }, 4);
                _ = ad.navigation.pagination(@src(), t, 1, &s.pager);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Menubar", "File / View / Help", .{});
                defer card.deinit();
                var checked = [_][]bool{ &s.menu_checked[0], &s.menu_checked[1], &s.menu_checked[2] };
                _ = ad.navigation.menubar(@src(), t, 0, &s.menubar, &.{ "File", "View", "Help" }, &.{ &file_menu, &view_menu, &help_menu }, &checked);
            }
            var card = ad.navigation.card(@src(), t, 3, "Navigation Menu", "Hover or click a trigger", .{});
            defer card.deinit();
            const items = [_]kit.navigation.navigation_menu.Item{ .{ .label = "Getting started", .has_panel = true }, .{ .label = "Components", .has_panel = true }, .{ .label = "Docs", .active = true } };
            if (ad.navigation.navigationMenu(@src(), t, 0, &s.navmenu, &items, s.frame_ms)) |open| {
                var p = ad.navigation.navigationPanel(@src(), t, 1);
                defer p.deinit();
                ui.text(@src(), t, 0, items[open].label, t.colors.popover_foreground, .heading, false);
                ui.muted(@src(), t, 1, "Panel content is supplied by the app.", false);
            }
        },
        else => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Sidebar", "Collapsible rail with groups", .{});
                defer card.deinit();
                var row = ui.row(@src(), t, 0, .{ .min_h = 170 });
                defer row.deinit();
                _ = ad.navigation.sidebar(@src(), t, 0, &s.demo_side, .{ .width = 180 }, &.{ "Platform", "Projects" }, &.{ .{ .label = "Playground", .id = 1 }, .{ .label = "Models", .id = 2, .badge = "3" }, .{ .label = "Design", .id = 3, .group = 1 }, .{ .label = "Sales", .id = 4, .group = 1 } }, 1120, 16_000);
                ui.muted(@src(), t, 1, "  Main area", true);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Scroll Area", "DVUI grid viewport: only visible rows are laid out", .{});
                defer card.deinit();
                ad.navigation.scrollArea(@src(), t, 0, 50, 140, 220, t, scrollItem);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Resizable", "Two panels; < > step the handle", .{});
                defer card.deinit();
                ad.navigation.resizable(@src(), t, 0, &s.split, 380, 70, t, panel);
            }
            {
                var card = ad.navigation.card(@src(), t, 3, "Carousel", "Prev/next and indicator dots", .{});
                defer card.deinit();
                ad.navigation.carousel(@src(), t, 0, &s.carousel, .{ .count = 5 }, 260, 70, SlideCtx{ .t = t }, slide);
            }
            var card = ad.navigation.card(@src(), t, 4, "Direction", "LTR / RTL item order", .{});
            defer card.deinit();
            if (ad.actions.button(@src(), t, 0, if (s.rtl) "RTL" else "LTR", .{ .variant = .outline, .size = .sm }, false)) s.rtl = !s.rtl;
            ad.navigation.directionRow(@src(), t, 1, if (s.rtl) .rtl else .ltr, 3, t, dirItem);
        },
    }
}

fn overlaysPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    var a = colBox(@src(), t);
    switch (s.page) {
        0 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Dialog / Alert Dialog", "Modal layers with backdrop", .{});
                defer card.deinit();
                var row = ui.row(@src(), t, 0, .{});
                defer row.deinit();
                if (ad.actions.button(@src(), t, 0, "Edit profile", .{ .variant = .outline }, true)) s.dialog.open();
                if (ad.actions.button(@src(), t, 1, "Delete account", .{ .variant = .destructive }, true)) s.alert_dialog.open();
            }
            var buf: [48]u8 = undefined;
            ui.muted(@src(), t, 1, ui.fmt(&buf, "Last alert result: {s}", .{@tagName(s.alert_result)}), false);
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            var card = ad.navigation.card(@src(), t, 2, "Sheet / Drawer", "Edge panels", .{});
            defer card.deinit();
            var row = ui.row(@src(), t, 0, .{});
            defer row.deinit();
            if (ad.actions.button(@src(), t, 0, "Open sheet", .{ .variant = .outline }, true)) s.sheet.open();
            if (ad.actions.button(@src(), t, 1, "Open drawer", .{ .variant = .outline }, true)) s.drawer.open(0);
        },
        1 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Popover", "", .{});
                defer card.deinit();
                if (ad.overlay.popover(@src(), t, 0, &s.popover, "Open popover", 240)) |p| {
                    var pp = p;
                    defer pp.end();
                    ui.text(@src(), t, 0, "Dimensions", t.colors.popover_foreground, .heading, false);
                    ui.muted(@src(), t, 1, "Set the dimensions for the layer.", false);
                }
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Tooltip / Hover Card", "Native floating tooltip; hover card with intent delay", .{});
                defer card.deinit();
                _ = ad.overlay.tooltip(@src(), t, 0, "Hover me", "Add to library");
                ad.overlay.hoverCard(@src(), t, 1, &s.hover, "@zevui", "Zevui", "Native Zig UI SDK - DVUI + SDL3.", s.frame_ms);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Dropdown Menu", "Shortcuts, checkbox, radio, disabled, destructive", .{});
                defer card.deinit();
                _ = ad.overlay.dropdownMenu(@src(), t, 0, &s.dropdown, "Open menu", &menu_items, &s.dropdown_checked);
            }
            var card = ad.navigation.card(@src(), t, 3, "Context Menu", "", .{});
            defer card.deinit();
            _ = ad.overlay.contextMenu(@src(), t, 0, &s.context, "Click here to open the context menu", &menu_items, &s.context_checked);
        },
        else => {
            var card = ad.navigation.card(@src(), t, 0, "Command", "Fuzzy search, groups, shortcuts", .{});
            defer card.deinit();
            if (ad.overlay.command(@src(), t, 0, &s.command, &command_entries, &s.command_edit, 380)) |i| s.command_last = i;
            if (s.command_last) |i| ui.muted(@src(), t, 1, command_entries[i].label, false);
            a.deinit();
            var b = colBox(@src(), t);
            b.deinit();
        },
    }
}
/// Draws an open modal surface instead of the page. Returns true when one was drawn.
fn modalLayers(s: *State, t: *const Tokens) !bool {
    if (ad.overlay.dialog(@src(), t, 0, &s.dialog, .{}, "Edit profile", "Make changes to your profile here.", 16_000)) |l| {
        var layer = l;
        defer layer.end();
        _ = ad.inputs.field(@src(), t, 0, &s.dialog_name, &s.dialog_field, .{ .label = "Name", .placeholder = "Pedro Duarte", .rules = &.{.required} });
        var f = ad.overlay.footer(@src(), t, 1);
        defer f.deinit();
        if (ad.actions.button(@src(), t, 1, "Save changes", .{}, true) and s.dialog_field.submit(&.{.required}, ui.sliceZ(&s.dialog_name))) {
            _ = s.dialog.close(.confirm);
            _ = s.toasts.push(.{ .title = "Profile saved", .kind = .success }, s.frame_ms);
        }
        return true;
    }
    if (s.alert_dialog.m.isOpen()) {
        const res = ad.overlay.alertDialog(@src(), t, 1, &s.alert_dialog, .{ .destructive = true, .confirm_label = "Delete" }, "Are you absolutely sure?", "This action cannot be undone.");
        if (res != .pending) s.alert_result = res;
        return true;
    }
    if (ad.overlay.sheet(@src(), t, 2, &s.sheet, .{ .side = .right, .size = 340 }, "Edit profile", "Side panel", 16_000)) |l| {
        var layer = l;
        _ = ad.inputs.field(@src(), t, 0, &s.dialog_name, &s.dialog_field, .{ .label = "Username", .placeholder = "@peduarte" });
        if (ad.actions.button(@src(), t, 1, "Save", .{}, false)) _ = s.sheet.close(.confirm);
        ad.overlay.sheetEnd(&layer, &s.sheet, .{ .side = .right });
        return true;
    }
    if (ad.overlay.drawer(@src(), t, 3, &s.drawer, .{ .snaps = &.{ 0.35, 0.6 } }, "Move goal", 700, 16_000)) |l| {
        var layer = l;
        ui.muted(@src(), t, 0, "Set your daily activity goal.", false);
        ad.overlay.drawerEnd(&layer);
        return true;
    }
    return false;
}

fn feedbackPage(s: *State, t: *const Tokens) void {
    var r = cols(t);
    defer r.deinit();
    var a = colBox(@src(), t);
    switch (s.page) {
        0 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Alert", "Semantic tones, independent of the accent", .{});
                defer card.deinit();
                _ = ad.feedback.alert(@src(), t, 0, &s.alert, .{ .variant = .info, .dismissible = true }, "Heads up!", "You can dismiss this alert.");
                inline for (.{ .default, .success, .warning, .destructive }, 0..) |v, i| {
                    var st: kit.feedback.alert.State = .{};
                    _ = ad.feedback.alert(@src(), t, 10 + i, &st, .{ .variant = v }, @tagName(v), "Alert body text.");
                }
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            var card = ad.navigation.card(@src(), t, 1, "Toast", "Bottom-right stack, auto-dismiss, action", .{});
            defer card.deinit();
            var row = ui.row(@src(), t, 0, .{});
            defer row.deinit();
            if (ad.actions.button(@src(), t, 0, "Success", .{ .variant = .outline }, true)) _ = s.toasts.push(.{ .title = "Event created", .description = "Sunday, December 27 at 9:00", .kind = .success, .action = "Undo" }, s.frame_ms);
            if (ad.actions.button(@src(), t, 1, "Error", .{ .variant = .outline }, true)) _ = s.toasts.push(.{ .title = "Upload failed", .kind = .@"error" }, s.frame_ms);
            if (ad.actions.button(@src(), t, 2, "Loading", .{ .variant = .outline }, true)) _ = s.toasts.push(.{ .title = "Uploading...", .kind = .loading, .duration_ms = 2000 }, s.frame_ms);
        },
        else => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Progress", "Determinate (animated) and indeterminate", .{});
                defer card.deinit();
                ad.feedback.progress(@src(), t, 0, &s.progress, 300, true, s.frame_ms);
                ad.feedback.progress(@src(), t, 1, &s.loading, 300, false, s.frame_ms);
                if (ad.actions.button(@src(), t, 2, "Advance", .{ .size = .sm, .variant = .outline }, false)) s.progress.set(@mod((s.progress.value orelse 0) + 0.13, 1.0), s.frame_ms);
            }
            {
                var card = ad.navigation.card(@src(), t, 1, "Spinner", "Animated dots (no font glyphs)", .{});
                defer card.deinit();
                var row = ui.row(@src(), t, 0, .{});
                defer row.deinit();
                ad.feedback.spinnerArc(@src(), t, 0, .sm, s.frame_ms);
                ad.feedback.spinnerArc(@src(), t, 1, .default, s.frame_ms);
                ad.feedback.spinnerArc(@src(), t, 2, .lg, s.frame_ms);
                ui.refresh();
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            {
                var card = ad.navigation.card(@src(), t, 2, "Skeleton", "Pulsing placeholders", .{});
                defer card.deinit();
                var row = ui.row(@src(), t, 0, .{});
                defer row.deinit();
                ad.feedback.skeleton(@src(), t, 0, .circle, 40, 40, s.frame_ms);
                var c = ui.col(@src(), t, 1, .{ .pad = ui.Pad.xy(8, 0) });
                defer c.deinit();
                ad.feedback.skeleton(@src(), t, 0, .text, 220, 12, s.frame_ms);
                ad.feedback.skeleton(@src(), t, 1, .text, 160, 12, s.frame_ms);
            }
            var card = ad.navigation.card(@src(), t, 3, "Empty", "", .{});
            defer card.deinit();
            if (ad.feedback.empty(@src(), t, 0, .{ .title = "No projects yet", .description = "Create your first project to get started.", .bordered = true }, "Create project"))
                _ = s.toasts.push(.{ .title = "Project created", .kind = .success }, s.frame_ms);
        },
    }
}

fn aiPage(s: *State, t: *const Tokens) !void {
    // Simulated streaming: append one word per few frames to the last assistant message.
    if (s.chat.status == .submitted or s.chat.status == .streaming) {
        if (s.frame_ms % 64 == 0) {
            if (s.reply_i < replies.len) {
                try s.chat.delta(s.gpa, replies[s.reply_i]);
                s.reply_i += 1;
            } else {
                s.chat.finish(true);
                s.reply_i = 0;
            }
        }
        ui.refresh();
    }
    var r = cols(t);
    defer r.deinit();
    var a = colBox(@src(), t);
    switch (s.page) {
        0 => {
            a.deinit();
            var card = ad.navigation.card(@src(), t, 0, "Chat", "Message Scroller + Message + Suggestion + Prompt Input", .{});
            defer card.deinit();
            _ = try ad.ai.chat(@src(), t, 0, &s.chat, s.gpa, &s.prompt, &s.prompt_edit, &.{ "What are the MOWA themes?", "Show the coverage matrix", "How do I install a component?" }, &s.suggest, 320, s.frame_ms);
        },
        1 => {
            {
                var card = ad.navigation.card(@src(), t, 0, "Model Selector", "", .{});
                defer card.deinit();
                _ = ad.ai.modelSelector(@src(), t, 0, &s.selector, &models, &s.selector_open, &s.selector_edit);
            }
            ad.ai.context(@src(), t, 1, .{ .input = 42_000, .output = 8_000, .reasoning = 3_000, .cached = 12_000 }, 200_000, .{ .input = 3e-6, .output = 15e-6, .cached = 0.3e-6 });
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            var card = ad.navigation.card(@src(), t, 2, "Sources / Inline Citation", "", .{});
            defer card.deinit();
            var row = ui.row(@src(), t, 0, .{});
            ui.text(@src(), t, 0, "Zevui follows shadcn conventions", t.colors.foreground, .body, true);
            ad.ai.inlineCitation(@src(), t, 1, &s.cite, &sources_list, s.frame_ms);
            row.deinit();
            _ = ad.ai.sources(@src(), t, 1, &s.sources, &sources_list);
        },
        2 => {
            ad.ai.chainOfThought(@src(), t, 0, &s.cot, &cot_steps);
            ad.ai.reasoning(@src(), t, 1, &s.reasoning, "Compared adapter coverage against the catalog and chose the remaining components to implement first.", s.frame_ms);
            if (s.frame_ms > 3000 and s.reasoning.streaming) s.reasoning.finish(s.frame_ms);
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            ad.ai.plan(@src(), t, 0, &s.plan_s, "Ship the DVUI kit", &plan_steps, s.frame_ms);
            ad.ai.task(@src(), t, 1, &s.task, "Apply MOWA tokens", &task_items, s.frame_ms);
        },
        3 => {
            const calls = [_]kit.ai.tool.Call{
                .{ .id = 1, .name = "registry.search", .phase = .output_available, .input = "{\"query\": \"dialog\"}", .output = "{\"hits\": 3}", .started_ms = 0, .finished_ms = 420 },
                .{ .id = 2, .name = "fs.write", .phase = .running, .input = "{\"path\": \"tokens.zig\"}", .started_ms = 0 },
            };
            ad.ai.tool(@src(), t, 0, &s.tool_view, calls[0], s.frame_ms);
            ad.ai.subagent(@src(), t, 1, &s.sub, .{ .name = "adapter-writer", .task = "Implement overlay adapters", .status = .running, .started_ms = 0 }, &calls, s.frame_ms);
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            _ = ad.ai.confirmation(@src(), t, 0, &s.confirm, &s.policy);
            var card = ad.navigation.card(@src(), t, 1, "Checkpoint", "", .{});
            defer card.deinit();
            _ = ad.ai.checkpoints(@src(), t, 0, &s.checkpoints);
        },
        else => {
            ad.ai.queue(@src(), t, 0, &s.queue);
            _ = ad.ai.terminal(@src(), t, 1, &s.term, "zig build", true, 8, s.frame_ms);
            {
                var card = ad.navigation.card(@src(), t, 2, "File Tree", "", .{});
                defer card.deinit();
                _ = ad.data.fileTree(@src(), t, 0, &s.files);
            }
            a.deinit();
            var b = colBox(@src(), t);
            defer b.deinit();
            ad.ai.testResults(@src(), t, 0, &test_suites, &s.test_filter);
            var frames: [8]kit.ai.stack_trace.Frame = undefined;
            const tr = kit.ai.stack_trace.parse(stack_text, &frames);
            ad.ai.stackTrace(@src(), t, 1, tr, &s.show_internal);
        },
    }
}
