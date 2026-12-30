//! FormAdapter: binds zstack-form (field paths, dirty/touched, sync validators, submit
//! lifecycle) to kit inputs. Inline errors + focus-first-invalid-field on submit.
const std = @import("std");
const f = @import("zstack_foundation");
const store = @import("zstack_store");
const zf = @import("zstack_form");

pub const Validator = zf.types.SyncValidator;
pub const DynValue = f.DynValue;

/// Which kit widget renders the field (all share the same binding contract).
pub const Widget = enum { input, textarea, checkbox, @"switch", radio_group, select, native_select, combobox, slider, date_picker, input_otp };

pub const FieldSpec = struct {
    name: []const u8,
    label: []const u8,
    widget: Widget = .input,
    on_change: ?Validator = null,
    on_blur: ?Validator = null,
    on_submit: ?Validator = null,
    ctx: ?*anyopaque = null,
    listen_to: []const []const u8 = &.{},
};

pub const FieldView = struct {
    label: []const u8,
    widget: Widget,
    error_text: ?[]const u8,
    touched: bool,
    dirty: bool,
    blurred: bool,
    /// Errors appear only after blur or a submit attempt (no shouting while typing).
    show_error: bool,
};

pub const SubmitResult = struct { ok: bool, first_invalid: ?usize, attempts: u32 };

pub const FormAdapter = struct {
    gpa: std.mem.Allocator,
    form: *zf.Form,
    specs: []const FieldSpec,
    edits_since_compact: u32 = 0,
    submitted: u32 = 0,

    pub fn create(gpa: std.mem.Allocator, sys: *store.ReactiveSystem, sched: f.Scheduler, defaults: DynValue, specs: []const FieldSpec) !FormAdapter {
        const form = try zf.Form.create(gpa, sys, sched, defaults);
        errdefer form.destroy();
        for (specs) |sp| {
            _ = try form.mountField(.{
                .name = sp.name,
                .validators = .{ .on_change = sp.on_change, .on_blur = sp.on_blur, .on_submit = sp.on_submit, .ctx = sp.ctx },
                .on_change_listen_to = sp.listen_to,
            });
        }
        return .{ .gpa = gpa, .form = form, .specs = specs };
    }
    pub fn destroy(self: *FormAdapter) void {
        self.form.destroy();
    }

    fn index(self: *const FormAdapter, name: []const u8) ?usize {
        for (self.specs, 0..) |sp, i| if (std.mem.eql(u8, sp.name, name)) return i;
        return null;
    }

    /// Text-like widgets. The string is copied into the form arena (callers may reuse buffers).
    pub fn setText(self: *FormAdapter, name: []const u8, value: []const u8) !void {
        const owned = try self.form.arena.allocator().dupe(u8, value);
        try self.setValue(name, .str(owned));
    }
    pub fn setBool(self: *FormAdapter, name: []const u8, v: bool) !void {
        try self.setValue(name, .boolean(v));
    }
    pub fn setNumber(self: *FormAdapter, name: []const u8, v: f64) !void {
        try self.setValue(name, .float(v));
    }
    pub fn setValue(self: *FormAdapter, name: []const u8, v: DynValue) !void {
        try self.form.setFieldValue(name, v, .{});
        // Blur/submit errors are stored per cause: re-run them so a fixed value clears them.
        if (self.form.field(name)) |fl| {
            if (fl.meta.is_blurred) self.form.validateField(fl, .blur);
            if (fl.meta.error_map.get(.submit) != null) self.form.validateField(fl, .submit);
            self.form.publish();
        }
        self.edits_since_compact += 1;
        if (self.edits_since_compact >= 256) {
            try self.form.compact();
            self.edits_since_compact = 0;
        }
    }
    pub fn blur(self: *FormAdapter, name: []const u8) void {
        self.form.handleBlur(name);
    }

    pub fn view(self: *const FormAdapter, name: []const u8) ?FieldView {
        const i = self.index(name) orelse return null;
        const fl = self.form.fields.get(name) orelse return null;
        const m = fl.meta;
        const err = m.error_map.get(.submit) orelse m.error_map.get(.blur) orelse m.error_map.get(.change);
        return .{
            .label = self.specs[i].label,
            .widget = self.specs[i].widget,
            .error_text = err,
            .touched = m.is_touched,
            .dirty = m.is_dirty,
            .blurred = m.is_blurred,
            .show_error = err != null and (m.is_blurred or self.form.submission_attempts > 0),
        };
    }
    pub fn text(self: *const FormAdapter, name: []const u8) []const u8 {
        const v = self.form.getFieldValue(name) orelse return "";
        return if (v == .string_val) v.string_val else "";
    }

    pub fn submit(self: *FormAdapter) !SubmitResult {
        try self.form.handleSubmit();
        const d = self.form.derived();
        return .{ .ok = d.is_submit_successful, .first_invalid = self.firstInvalid(), .attempts = d.submission_attempts };
    }
    /// Index (in spec order) of the field that should receive focus after a failed submit.
    pub fn firstInvalid(self: *const FormAdapter) ?usize {
        for (self.specs, 0..) |sp, i| {
            const fl = self.form.fields.get(sp.name) orelse continue;
            if (fl.meta.error_map.any()) return i;
        }
        return null;
    }
    pub fn state(self: *const FormAdapter) zf.types.FormDerivedFlags {
        return self.form.derived();
    }
};

/// Ready-made validators for the gallery and apps.
pub const validators = struct {
    pub fn required(_: ?*anyopaque, v: DynValue) ?[]const u8 {
        return switch (v) {
            .undefined_val, .null_val => "Required",
            .string_val => |s| if (std.mem.trim(u8, s, " ").len == 0) "Required" else null,
            .bool_val => |b| if (!b) "Required" else null,
            else => null,
        };
    }
    pub fn email(_: ?*anyopaque, v: DynValue) ?[]const u8 {
        if (v != .string_val or v.string_val.len == 0) return null;
        const s = v.string_val;
        const at = std.mem.indexOfScalar(u8, s, '@') orelse return "Enter a valid email";
        if (at == 0 or std.mem.indexOfScalarPos(u8, s, at, '.') == null or s[s.len - 1] == '.') return "Enter a valid email";
        return null;
    }
    pub fn minLen8(_: ?*anyopaque, v: DynValue) ?[]const u8 {
        if (v != .string_val) return null;
        return if (v.string_val.len < 8) "At least 8 characters" else null;
    }
};

const tt = std.testing;

test "form lifecycle: dirty/touched, blur-gated errors, focus-first-invalid, successful submit" {
    var sys = store.ReactiveSystem.init(tt.allocator);
    defer sys.deinit();
    var vs = f.VirtualScheduler.init(tt.allocator);
    defer vs.deinit();
    const specs = [_]FieldSpec{
        .{ .name = "name", .label = "Name", .on_change = validators.required, .on_submit = validators.required },
        .{ .name = "email", .label = "Email", .on_blur = validators.email, .on_submit = validators.required },
        .{ .name = "terms", .label = "Accept terms", .widget = .checkbox, .on_submit = validators.required },
    };
    var fa = try FormAdapter.create(tt.allocator, &sys, vs.scheduler(), .obj(&.{}), &specs);
    defer fa.destroy();

    const r0 = try fa.submit();
    try tt.expect(!r0.ok);
    try tt.expectEqual(@as(?usize, 0), r0.first_invalid);
    try tt.expect(fa.view("name").?.show_error);

    var buf: [32]u8 = undefined;
    @memcpy(buf[0..3], "Ada");
    try fa.setText("name", buf[0..3]);
    @memset(&buf, 0); // caller reuses its buffer
    try tt.expectEqualStrings("Ada", fa.text("name"));
    try tt.expect(fa.view("name").?.dirty);
    try tt.expect(fa.view("name").?.error_text == null);

    try fa.setText("email", "ada@");
    try tt.expect(!fa.view("email").?.blurred);
    fa.blur("email");
    try tt.expectEqualStrings("Enter a valid email", fa.view("email").?.error_text.?);
    try fa.setText("email", "ada@lovelace.dev");
    try tt.expect(fa.view("email").?.error_text == null);
    try tt.expectEqual(@as(?usize, 2), fa.firstInvalid());

    try fa.setBool("terms", true);
    const r1 = try fa.submit();
    try tt.expect(r1.ok);
    try tt.expectEqual(@as(?usize, null), r1.first_invalid);
    try tt.expectEqual(@as(u32, 2), r1.attempts);
}
