//! Reusable Zevui build helper. This is a build-time Zig module, not a CLI.
//! addApp operates on the consumer Build so the consumer chooses its SDK pins.
//! The public Zig runtime module is exposed from this package's build() step.
//! Consumers must declare DVUI explicitly when using addApp (opt-in linking).
const std = @import("std");
pub const Config = @import("src/config.zig").Config;
pub const Override = @import("src/config.zig").Override;
pub const resolve = @import("src/config.zig").resolve;

pub const AppOptions = struct {
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    root_source_file: []const u8,
    portable_gui: bool = false,
    windows_console: bool = false,
    windows_resource: ?[]const u8 = null,
    windows_icon_directory: ?[]const u8 = null,
    install: bool = true,
    run_step: ?[]const u8 = "run",
    /// `sdl3-app` is provided for compatibility with dvui-demo/just run.
    dvui_run_alias: bool = false,
};

pub const AppResult = struct {
    executable: *std.Build.Step.Compile,
    config_options: *std.Build.Step.Options,
};

/// Inject config into the application as `@import("zevui_config")`.
/// This avoids importing a .zon outside the src/ module root at runtime.
pub fn configOptions(b: *std.Build, cfg: Config) *std.Build.Step.Options {
    const opts = b.addOptions();
    opts.addOption([]const u8, "name", cfg.identity.name);
    opts.addOption([]const u8, "title", cfg.identity.title);
    opts.addOption([]const u8, "display_name", cfg.identity.display_name);
    opts.addOption([]const u8, "short_name", cfg.identity.short_name);
    opts.addOption([]const u8, "screen_name", cfg.identity.screen_name);
    opts.addOption([]const u8, "version", cfg.identity.version);
    opts.addOption([]const u8, "organization", cfg.identity.organization);
    opts.addOption([]const u8, "application", cfg.identity.application);
    opts.addOption(u32, "window_width", cfg.window.width);
    opts.addOption(u32, "window_height", cfg.window.height);
    opts.addOption(u32, "window_min_width", cfg.window.min_width);
    opts.addOption(u32, "window_min_height", cfg.window.min_height);
    opts.addOption([]const u8, "theme", cfg.appearance.theme);
    opts.addOption([]const u8, "accent", cfg.appearance.accent);
    opts.addOption([]const u8, "density", cfg.appearance.density);
    opts.addOption(bool, "has_zdata", cfg.modules.zdata);
    return opts;
}

pub fn addApp(b: *std.Build, cfg: Config, options: AppOptions) AppResult {
    @import("src/config.zig").validate(cfg) catch |err|
        std.debug.panic("invalid zevui.zon: {s}", .{@errorName(err)});
    const target = options.target;
    const optimize = options.optimize;
    const dvui_dep = if (options.portable_gui)
        b.dependency("dvui", .{
            .target = target,
            .optimize = optimize,
            .backend = .sdl3,
            .freetype = false,
            .@"tiny-file-dialogs" = false,
            .@"tree-sitter" = false,
        })
    else
        b.dependency("dvui", .{ .target = target, .optimize = optimize, .backend = .sdl3 });

    const module = b.createModule(.{
        .root_source_file = b.path(options.root_source_file),
        .target = target,
        .optimize = optimize,
    });
    module.addImport("dvui", dvui_dep.module("dvui_sdl3"));
    const cfg_options = configOptions(b, cfg);
    module.addOptions("zevui_config", cfg_options);
    // ZData is opt-in; the minimal app has no ZData import or linkage.
    if (cfg.modules.zdata) {
        const dep = b.dependency("zdata", .{ .target = target, .optimize = optimize });
        module.addImport("zdata", dep.module("zdata"));
    }

    const exe = b.addExecutable(.{
        .name = cfg.identity.name,
        .root_module = module,
    });
    if (target.result.os.tag == .windows) {
        if (!options.windows_console) exe.subsystem = .windows;
        if (options.windows_resource) |resource| {
            if (options.windows_icon_directory) |dir| {
                exe.root_module.addWin32ResourceFile(.{
                    .file = b.path(resource),
                    .include_paths = &.{b.path(dir)},
                });
            }
        }
    }

    if (options.install) b.installArtifact(exe);
    if (options.run_step) |name| {
        const run_cmd = b.addRunArtifact(exe);
        if (options.install) run_cmd.step.dependOn(b.getInstallStep());
        run_cmd.addPassthruArgs();
        const run_step = b.step(name, "Run a Zevui DVUI/SDL3 application");
        run_step.dependOn(&run_cmd.step);
        if (options.dvui_run_alias) {
            const alias = b.step("sdl3-app", "Run the DVUI/SDL3 app");
            alias.dependOn(&run_cmd.step);
        }
    }
    return .{ .executable = exe, .config_options = cfg_options };
}

/// Developer-experience knobs shared by every test artifact.
pub const Dev = struct {
    filters: []const []const u8 = &.{},
    use_llvm: ?bool = null,
    check: *std.Build.Step,

    pub fn init(b: *std.Build) Dev {
        return .{
            .filters = b.option([]const []const u8, "test-filter", "Only run tests whose name contains this string (repeatable)") orelse &.{},
            .use_llvm = b.option(bool, "use-llvm", "Force (true) or skip (false) the LLVM backend; false = fast self-hosted Debug builds on x86_64") orelse null,
            .check = b.step("check", "Compile every test/example without running them (cache-shared with `test`; pair with --watch)"),
        };
    }
    /// Creates a test artifact, registers its compile in `check`, returns the run step.
    pub fn testRun(d: Dev, b: *std.Build, m: *std.Build.Module) *std.Build.Step {
        const t = b.addTest(.{ .root_module = m, .filters = d.filters, .use_llvm = d.use_llvm });
        // Request the binary so `check` shares the cache with `test` (no-emit compiles
        // are never cached and would re-analyse everything on every invocation).
        _ = t.getEmittedBin();
        d.check.dependOn(&t.step);
        return &b.addRunArtifact(t).step;
    }
};

/// Public standalone Zig package entrypoint: cd framework && zig build test.
/// Exposes `@import("zevui")` with design tokens, hooks, and DVUI adapters.
/// Opt-in external engines. ZStack and ZLucide stay in sibling checkouts
/// (`../zstack`, `../zlucide` next to the zevui repo) and are never vendored.
pub const KitFeatures = struct {
    enable_zstack: bool = true,
    enable_zlucide: bool = true,
    enable_zstack_data: bool = false,
    zstack_path: []const u8 = "../../zstack",
};

/// `default_zstack` is relative to the calling build root ("../../zstack" from framework/,
/// "../zstack" from the repo root). `-Dzstack-path` may be relative to that root or absolute.
pub fn kitFeatures(b: *std.Build, default_zstack: []const u8) KitFeatures {
    const zstack = b.option(bool, "enable_zstack", "Link ZStack headless engines (store, pacer, hotkeys, form, virtual, table, charts)") orelse true;
    return .{
        .enable_zstack = zstack,
        .enable_zlucide = b.option(bool, "enable_zlucide", "Link the ZLucide icon adapter (only referenced icons are embedded)") orelse true,
        .enable_zstack_data = zstack and (b.option(bool, "enable_zstack_data", "Also link zstack-query/zstack-db for the data_binding adapter") orelse false),
        .zstack_path = resolveDir(b, b.option([]const u8, "zstack-path", "ZStack workspace directory (relative to this build root, or absolute)") orelse default_zstack),
    };
}

const ZstackSpec = struct { name: []const u8, dir: []const u8, file: []const u8 = "src/root.zig", deps: []const []const u8 };
const zstack_specs = [_]ZstackSpec{
    .{ .name = "zstack_foundation", .dir = "zstack-foundation", .deps = &.{} },
    .{ .name = "zstack_harness", .dir = "zstack-harness", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_store", .dir = "zstack-store", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_pacer_lite", .dir = "zstack-pacer", .file = "src/lite.zig", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_hotkeys", .dir = "zstack-hotkeys", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_form", .dir = "zstack-form", .deps = &.{ "zstack_foundation", "zstack_store", "zstack_pacer_lite" } },
    .{ .name = "zstack_virtual", .dir = "zstack-virtual", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_table", .dir = "zstack-table", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_table_virtual", .dir = "zstack-table-virtual", .deps = &.{ "zstack_foundation", "zstack_table", "zstack_virtual" } },
    .{ .name = "zstack_charts", .dir = "zstack-charts", .deps = &.{"zstack_foundation"} },
    // Opt-in (enable_zstack_data): reactive queries and live collections.
    .{ .name = "zstack_query", .dir = "zstack-query", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_db_ivm", .dir = "zstack-db-ivm", .deps = &.{"zstack_foundation"} },
    .{ .name = "zstack_db", .dir = "zstack-db", .deps = &.{ "zstack_foundation", "zstack_db_ivm" } },
};
const zstack_ui_count = 10; // specs[0..10] are UI engines; the rest are data-only.

/// Module graph for the ZStack packages, built straight from the sibling sources
/// (the zstack repos pin dev URLs, so `b.dependency` is not used here).
/// Never includes zstack-wasm-sdk or zstack-charts-renderers.
pub const Zstack = struct {
    modules: [zstack_specs.len]?*std.Build.Module = @splat(null),

    pub fn get(z: *const Zstack, name: []const u8) ?*std.Build.Module {
        for (zstack_specs, 0..) |sp, i| if (std.mem.eql(u8, sp.name, name)) return z.modules[i];
        return null;
    }
};

fn resolveDir(b: *std.Build, p: []const u8) []const u8 {
    if (std.fs.path.isAbsolute(p)) return p;
    return b.root.joinString(b.allocator, p) catch @panic("OOM");
}

pub fn zstackModules(b: *std.Build, f: KitFeatures, target: std.Build.ResolvedTarget, optimize: std.builtin.OptimizeMode) Zstack {
    var z: Zstack = .{};
    if (!f.enable_zstack) return z;
    const base = f.zstack_path;
    std.Io.Dir.cwd().access(b.graph.io, base, .{}) catch std.debug.panic(
        "ZStack not found at '{s}'. Clone zstack next to zevui (../zstack), pass -Dzstack-path=<dir>, or build with -Denable_zstack=false.",
        .{base},
    );
    const n: usize = if (f.enable_zstack_data) zstack_specs.len else zstack_ui_count;
    for (zstack_specs[0..n], 0..) |sp, i| {
        const file = std.fs.path.join(b.allocator, &.{ base, sp.dir, sp.file }) catch @panic("OOM");
        const imports = b.allocator.alloc(std.Build.Module.Import, sp.deps.len) catch @panic("OOM");
        for (sp.deps, imports) |d, *slot| slot.* = .{ .name = d, .module = z.get(d) orelse std.debug.panic("zstack dep order: {s}", .{d}) };
        z.modules[i] = b.createModule(.{ .root_source_file = .{ .cwd_relative = file }, .target = target, .optimize = optimize, .imports = imports });
    }
    return z;
}

/// Adds `zevui_kit_options`, ZStack modules and the lazy `zlucide` dependency to `m`.
pub fn addKitImports(b: *std.Build, m: *std.Build.Module, f: KitFeatures, z: *const Zstack, with_harness: bool) void {
    const opts = b.addOptions();
    opts.addOption(bool, "enable_zstack", f.enable_zstack);
    opts.addOption(bool, "enable_zlucide", f.enable_zlucide);
    opts.addOption(bool, "enable_zstack_data", f.enable_zstack_data);
    m.addOptions("zevui_kit_options", opts);
    for (zstack_specs, 0..) |sp, i| if (z.modules[i]) |zm| {
        if (!with_harness and std.mem.eql(u8, sp.name, "zstack_harness")) continue;
        m.addImport(sp.name, zm);
    };
    if (f.enable_zlucide) {
        if (b.lazyDependency("zlucide", .{ .target = m.resolved_target orelse b.graph.host, .optimize = m.optimize orelse .debug })) |dep| m.addImport("zlucide", dep.module("zlucide"));
    }
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const features = kitFeatures(b, "../../zstack");
    const dev = Dev.init(b);
    const zs = zstackModules(b, features, target, optimize);
    const zevui_mod = b.addModule("zevui", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });
    addKitImports(b, zevui_mod, features, &zs, false);

    const test_step = b.step("test", "Test Zevui's framework (without CSV/ZData)");
    const core_step = b.step("test-core", "Only the dependency-free core tests (tokens, sx, icon, config, models)");
    core_step.dependOn(dev.testRun(b, b.createModule(.{
        .root_source_file = b.path("src/core_test.zig"),
        .target = target,
        .optimize = optimize,
    })));
    test_step.dependOn(core_step);

    // One shared DVUI contract shim module for every headless target.
    const contract_dvui = b.createModule(.{
        .root_source_file = b.path("testing/dvui_contract/dvui.zig"),
        .target = target,
        .optimize = optimize,
    });
    const contract_step = b.step("dvui-contract", "Compile+run DVUI adapters against the pinned-API contract");
    contract_step.dependOn(dev.testRun(b, b.createModule(.{
        .root_source_file = b.path("src/ui/dvui_contract_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "dvui", .module = contract_dvui }},
    })));
    test_step.dependOn(contract_step);

    const adapters_mod = b.createModule(.{
        .root_source_file = b.path("src/ui/kit_adapters_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "dvui", .module = contract_dvui }},
    });
    addKitImports(b, adapters_mod, features, &zs, true);
    const adapters_step = b.step("adapters", "Test ZStack/ZLucide adapters (respects -Denable_zstack / -Denable_zlucide)");
    adapters_step.dependOn(dev.testRun(b, adapters_mod));
    test_step.dependOn(adapters_step);

    // `zevui` wired to the contract shim: shared by the gallery and `el` example tests.
    const headless_zevui = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "dvui", .module = contract_dvui }},
    });
    addKitImports(b, headless_zevui, features, &zs, false);
    const headless_imports: []const std.Build.Module.Import = &.{ .{ .name = "dvui", .module = contract_dvui }, .{ .name = "zevui", .module = headless_zevui } };

    const gallery_mod = b.createModule(.{
        .root_source_file = b.path("../examples/ui-kit-gallery/contract_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = headless_imports,
    });
    addKitImports(b, gallery_mod, features, &zs, true);
    b.step("gallery-contract", "Render every gallery/workbench page against the DVUI contract shim").dependOn(dev.testRun(b, gallery_mod));

    const el_step = b.step("el-contract", "Run the GPUI-style `el` counter example headlessly");
    el_step.dependOn(dev.testRun(b, b.createModule(.{
        .root_source_file = b.path("../examples/el-counter/contract_test.zig"),
        .target = target,
        .optimize = optimize,
        .imports = headless_imports,
    })));
    test_step.dependOn(el_step);

    const size_probe = b.addExecutable(.{ .name = "kit-size-probe", .use_llvm = dev.use_llvm, .root_module = b.createModule(.{
        .root_source_file = b.path("testing/size_probe.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "zevui", .module = zevui_mod }},
    }) });
    b.step("size-probe", "Build a tiny binary that renders kit icons (compare -Denable_zlucide=true/false)").dependOn(&b.addInstallArtifact(size_probe, .{}).step);

    // Scoped to code owned by the kit/DX layer; legacy app sources keep their layout (tests pin it).
    const fmt_paths: []const std.Build.LazyPath = &.{ b.path("build.zig"), b.path("src/ui/kit"), b.path("src/core_test.zig"), b.path("testing"), b.path("../examples/el-counter"), b.path("../examples/ui-kit-gallery") };
    b.step("fmt", "Format framework + examples in place").dependOn(&b.addFmt(.{ .paths = fmt_paths }).step);
    b.step("fmt-check", "Fail if any Zig file is not zig-fmt clean").dependOn(&b.addFmt(.{ .paths = fmt_paths, .check = true }).step);
}
