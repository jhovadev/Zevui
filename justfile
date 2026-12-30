# ZData CSV Reader — DVUI/SDL3 application recipes.
# Requirements: just, Zig 0.17.1, Python 3 (for repository checks).
# Run `just --list` to see supported commands.
set shell := ["bash", "-eu", "-o", "pipefail", "-c"]
set positional-arguments := true

# Display all recipes.
@default:
    just --list

# Check tooling, manifest state and the SDK integration (no downloads).
@doctor:
    @echo 'Zig:'
    zig version
    @echo 'Just:'
    just --version
    python3 scripts/check_layout.py

# F6B.1: fail fast if a different Zig executable is on PATH.
# Do not compile with mismatched build API packages or silently patch zig-pkg.
@zig-preflight:
    python3 scripts/zig_preflight.py

# First-time setup: pin the ZData SDK in build.zig.zon; commit the resulting manifest.
@setup:
    zig fetch --save=zdata git+https://github.com/jhovadev/zigdataengine.git
    python3 scripts/check_layout.py

# Run all parser/search unit tests locally in Debug mode.
@test:
    zig build test

# Run unit tests locally with ReleaseSafe checks.
@test-safe:
    zig build test -Doptimize=ReleaseSafe

# Compile the headless tests without running them (safe for foreign targets).
@test-compile:
    zig build test-compile -Doptimize=ReleaseSafe

# Validate integration and run headless tests; no GUI/display required.
# F6C Python contracts execute the compiled TypeScript CLI/planner: refresh dist first.
# registry-check does not download dependencies; run just initializr-setup once if missing.
@check:
    just zig-preflight
    just registry-check
    python3 tools/sync_skills.py --check
    cd framework && zig build fmt-check && zig build test gallery-contract && zig build test gallery-contract -Denable_zstack=false -Denable_zlucide=false
    python3 scripts/check_layout.py
    python3 -m unittest discover -s tests -v
    zig build test -Doptimize=ReleaseSafe

# Format framework + examples (zig fmt via the framework build step)
@fmt:
    cd framework && zig build fmt

# Fail if any Zig file is not zig-fmt clean
@fmt-check:
    cd framework && zig build fmt-check

# Compile the native SDL3 app into zig-out/bin.
@build:
    just zig-preflight
    zig build -Doptimize=ReleaseFast

# Run the native DVUI/SDL3 app (requires a graphical session).
@run:
    zig build sdl3-app -Doptimize=ReleaseFast

# Build a native executable with optional font, dialog, parser dependencies off.
@build-portable:
    zig build -Doptimize=ReleaseFast -Dportable-gui=true

# Run the reduced-dependency GUI; open files with the Route/Ruta control.
@run-portable:
    zig build run -Doptimize=ReleaseFast -Dportable-gui=true

# Benchmark on the bundled non-sensitive CSV fixture (replace with your own file as needed).
@bench:
    zig build bench -Doptimize=ReleaseFast -- testdata/sample_1500.csv

# List explicitly supported cross-compilation triples.
@targets:
    python3 scripts/targets.py --list

# Explain required SDKs, what is available locally and what remains unverified.
@sdk-doctor target:
    python3 scripts/sdk_doctor.py --target "$1"

# Compile headless Zig tests for a foreign target. Does NOT execute them.
@cross-headless target:
    python3 scripts/targets.py "$1"
    zig build test-compile -Dtarget="$1" -Doptimize=ReleaseSafe

# Build the DVUI/SDL3 executable for a foreign target; outputs in dist/<target>/bin.
# GUI backend transitive dependencies / platform SDKs may block some targets.
@cross target:
    python3 scripts/targets.py "$1"
    python3 scripts/sdk_doctor.py --target "$1" --require-build
    zig build -Dtarget="$1" -Doptimize=ReleaseFast -Dportable-gui=true --prefix "dist/$1"

# Platform shortcuts (each compiles, never runs a foreign binary).
@linux-x64:
    just cross x86_64-linux-gnu

@linux-arm64:
    just cross aarch64-linux-gnu

@windows-x64:
    just cross x86_64-windows-gnu

@windows-arm64:
    just cross aarch64-windows-gnu

@macos-x64:
    just cross x86_64-macos

@macos-arm64:
    just cross aarch64-macos

# Validate Windows PE subsystem after `just windows-x64` succeeds.
@windows-gui-check:
    python3 scripts/verify_windows_gui.py dist/x86_64-windows-gnu/bin/zevui-csv-explorer.exe

# Compile a Windows GUI with an attached console for crash/SDL debugging.
@windows-console-debug:
    python3 scripts/sdk_doctor.py --target x86_64-windows-gnu --require-build
    zig build -Dtarget=x86_64-windows-gnu -Doptimize=ReleaseSafe -Dportable-gui=true -Dwindows-console=true --prefix "dist/windows-console-debug"

# Build the second DVUI app (no ZData), using the same Zevui addApp helper.
@minimal:
    just zig-preflight
    zig build minimal -Doptimize=ReleaseSafe

# Run the independent DVUI-only example (requires a graphical desktop).
@run-minimal:
    zig build minimal-run -Doptimize=ReleaseFast

# Wire the local SDK without rewriting any previously pinned ZData/DVUI hashes.
@f3-wire:
    python3 tools/f3_wire_manifest.py

# Test the standalone Zevui SDK package independently of CSV/ZData.
@framework-check:
    just zig-preflight
    cd framework && zig build test -Doptimize=ReleaseSafe

# Install Initializr frontend dependencies (Node 24+, Bun).
@initializr-setup:
    cd apps/initializr && bun install

# SolidStart Initializr on http://127.0.0.1:8765; first run installs dependencies.
@initializr:
    @if [ ! -d apps/initializr/node_modules ]; then \
      echo 'Installing Initializr dependencies (first run)...'; \
      (cd apps/initializr && bun install); \
    fi
    cd apps/initializr && bun run dev

# Diagnostic only: render the Initializr on the client to isolate SSR hydration errors.
@initializr-csr:
    cd apps/initializr && ZEVUI_INITIALIZR_CSR=1 bun run dev

# Build the SolidStart frontend/API for a Node-compatible runtime.
@initializr-build:
    cd apps/initializr && bun run typecheck && bun run build

# Generate a Zig project using the same TypeScript engine as the web route.
# Exported recipe parameter prevents shell interpolation and command injection.
@new $name:
    apps/initializr/node_modules/.bin/tsc -p packages/initializr-core/tsconfig.json
    node packages/initializr-core/scripts/new.mjs "$name"

# Production TS generator tests plus frozen Python output-oracle tests.
@initializr-check:
    apps/initializr/node_modules/.bin/tsc -p packages/initializr-core/tsconfig.json
    node --test packages/initializr-core/tests/generator.test.mjs
    python3 -m unittest discover -s tests -p 'test_initializr*.py' -v

# Verify registry schema, pure planner and its deterministic Zig project plan.
@registry-check:
    python3 tools/build_registry.py --check
    @if [ ! -x apps/initializr/node_modules/.bin/tsc ]; then echo 'Run just initializr-setup first (TypeScript toolchain missing)' >&2; exit 1; fi
    apps/initializr/node_modules/.bin/tsc -p packages/initializr-core/tsconfig.json
    node --test packages/initializr-core/tests/*.test.mjs
    python3 -m unittest discover -s tests -p 'test_registry*.py' -v

# Run registry, deterministic ZIP, CLI and historical oracle tests.
@ecosystem-check:
    just registry-check
    just initializr-check

# F4 registry: validate independent addon manifests, generated metadata and lockstep catalog.
@registry-build:
    python3 tools/build_registry.py --write

@registry-manifests-check:
    python3 tools/build_registry.py --check

# Zig pure addons compile and test as separate packages; no DVUI/SDL/ZData imports.
@addons-check:
    just zig-preflight
    cd addons/memory-store && zig build test -Doptimize=ReleaseSafe
    cd addons/design-tokens && zig build test -Doptimize=ReleaseSafe

# Verify published addon pin on demand (requires network); never fabricate hashes.
@pin-addon id url:
    python3 tools/pin_addon.py "$1" --url "$2" --write

# F6A experimental package: opt-in, independent from framework and F5 initializr.
# `bundled` requires a separate, verified one-time vendor bootstrap.
@sqlite-addon-check:
    just zig-preflight
    cd addons/storage-sqlite && zig build test -Dsqlite=off -Doptimize=ReleaseSafe
    cd addons/storage-sqlite && zig build test -Dsqlite=system -Doptimize=ReleaseSafe

@sqlite-vendor:
    python3 addons/storage-sqlite/tools/vendor_sqlite.py

@sqlite-bundled-check:
    just zig-preflight
    python3 addons/storage-sqlite/tools/vendor_sqlite.py --check
    cd addons/storage-sqlite && zig build test -Dsqlite=bundled -Doptimize=ReleaseSafe

# F6B: validate the generator's new native SQLite source-copy selection.
# No download occurs during these checks; system mode needs sqlite3 dev libraries.
@sqlite-initializr-check:
    just zig-preflight
    just registry-check
    @tmpdir=$(mktemp -d); trap 'rm -rf "$tmpdir"' EXIT; \
      node packages/initializr-core/scripts/new.mjs sqlite-smoke --addon sqlite --output "$tmpdir"; \
      cd "$tmpdir/sqlite-smoke"; \
      zig build test -Dsqlite=system -Doptimize=ReleaseSafe; \
      zig build test -Dsqlite=off -Doptimize=ReleaseSafe

# F6C: offline native SQLite package and generated starter gates (OS-specific).
# Requires `just registry-check` or `just initializr-check` to compile TypeScript first.
@sqlite-portability-check:
    just zig-preflight
    python3 scripts/sqlite_portability_smoke.py

# Linux host additionally exercises SQLite installed via the system linker.
@sqlite-portability-linux:
    just zig-preflight
    python3 scripts/sqlite_portability_smoke.py --system

# This is an experimental GUI build gate, separate from SQLite's proven API.
@sqlite-portability-gui:
    just zig-preflight
    python3 scripts/sqlite_portability_smoke.py --gui

# Source-owned DVUI component gallery, separate from the addon registry.
@components:
    @echo "Zevui Components: http://127.0.0.1:8765/components"
    cd apps/initializr && bun run dev

@components-check:
    python3 tools/kit_registry.py check
    python3 tools/components.py verify
    python3 -m unittest tests.test_components_registry tests.test_components_f9 tests.test_components_f93 -v
    node packages/zevui-cli/scripts/build-registry.mjs --check

# Install native component source into an already-generated Zig project.
@component-add component project:
    python3 tools/components.py add "$1" --project "$2"

@component-status component project:
    python3 tools/components.py status "$1" --project "$2"

@component-update component project:
    python3 tools/components.py update "$1" --project "$2"

# F9 native CLI: Node is used only to verify/regenerate distribution snapshots.
# All `zevui` CLI behavior is implemented in Zig 0.17.1.
@components-cli-check:
    just zig-preflight
    node packages/zevui-cli/scripts/build-registry.mjs --check
    cd packages/zevui-cli && zig build test -Doptimize=ReleaseSafe
    cd packages/zevui-cli && zig build -Doptimize=ReleaseSafe

# End-to-end smoke with an isolated minimal Zig project (no DVUI runtime needed).
# Verifies init/add/doctor/diff, checksums, and refusal to replace edited files.
@components-cli-smoke:
    just components-cli-check
    python3 scripts/components_cli_smoke.py --cli packages/zevui-cli/zig-out/bin/zevui

@components-cli-list:
    just zig-preflight
    zig run packages/zevui-cli/src/main.zig -O ReleaseSafe -- list

@components-cli-init project:
    just zig-preflight
    zig run packages/zevui-cli/src/main.zig -O ReleaseSafe -- init --project "$1"

@components-cli-add project component:
    just zig-preflight
    zig run packages/zevui-cli/src/main.zig -O ReleaseSafe -- add --project "$1" "$2"

@components-cli-doctor project:
    just zig-preflight
    zig run packages/zevui-cli/src/main.zig -O ReleaseSafe -- doctor --project "$1"

# Native UI kit: models + bridge + offline DVUI contract (framework), gallery contract, registry.
@kit-check:
    just zig-preflight
    python3 tools/kit_registry.py check
    python3 tools/components.py verify
    cd framework && zig build test -Doptimize=ReleaseSafe
    cd framework && zig build gallery-contract
    zig test --dep zevui_ui_kit -Mroot=examples/ui-kit/compose.zig -Mzevui_ui_kit=framework/src/ui/kit/kit.zig
    python3 tools/kit_docs.py --check
    python3 -m unittest tests.test_ui_kit -v

# Install every kit item alone with the native CLI and test it (slow; ~116 zig test runs).
@kit-isolation:
    just components-cli-check
    python3 tools/kit_isolation.py --cli packages/zevui-cli/zig-out/bin/zevui

# Regenerate kit manifests and every derived registry snapshot after editing kit sources.
@kit-registry:
    python3 tools/kit_gen_root.py
    python3 tools/kit_registry.py generate
    python3 tools/components.py catalog --write
    cd packages/zevui-cli && node scripts/build-registry.mjs

# Run the native DVUI/SDL3 UI kit gallery (requires a graphical session).
@ui-kit-gallery:
    just zig-preflight
    zig build ui-kit-gallery -Doptimize=ReleaseFast

# --- UI kit: ZStack (../zstack) + ZLucide (../zlucide) ---------------------------------
# Default build/test enable both adapters; `*-min` proves the dependency-free build.

# Framework tests: core, DVUI contract, kit, ZStack + ZLucide adapters.
@kit-test:
    cd framework && zig build test --summary all

# Minimal build: no ZStack, no ZLucide (text icon fallbacks).
@build-min:
    cd framework && zig build test --summary all -Denable_zstack=false -Denable_zlucide=false

# Adapter matrix (each flag on/off) — all must pass.
@adapters:
    cd framework && zig build adapters --summary all
    cd framework && zig build adapters --summary all -Denable_zstack=false
    cd framework && zig build adapters --summary all -Denable_zlucide=false
    cd framework && zig build adapters --summary all -Denable_zstack=false -Denable_zlucide=false

# Headless gallery + workbench render against the DVUI contract (no SDL needed).
@gallery-check:
    cd framework && zig build gallery-contract --summary all

# Run the native gallery / workbench (needs DVUI + SDL3).
@gallery:
    zig build ui-kit-gallery

# Binary-size probe for -Denable_zlucide=true|false (ReleaseSmall).
@size:
    cd framework && zig build size-probe -Doptimize=ReleaseSmall -Denable_zlucide=true && ls -l zig-out/bin/kit-size-probe
    cd framework && zig build size-probe -Doptimize=ReleaseSmall -Denable_zlucide=false && ls -l zig-out/bin/kit-size-probe

# Per-component install isolation through the native CLI (report -> zig-out/).
@isolation:
    cd packages/zevui-cli && zig build
    python3 tools/kit_isolation.py --cli packages/zevui-cli/zig-out/bin/zevui

# Regenerate kit manifests, the single CLI bundle and the web catalog.
@sync-registry:
    python3 tools/kit_gen_root.py
    python3 tools/kit_registry.py generate
    node packages/zevui-cli/scripts/build-registry.mjs
    python3 tools/components.py verify

# Canonical SKILL.md -> .agents symlink + npm copy.
@sync-skills:
    python3 tools/sync_skills.py --write

# Regenerate docs/ui-kit from sources.
@docs:
    python3 tools/kit_docs.py

# Evidence-first dedup of stale copies (dry run; pass --apply to execute).
@cleanup *args:
    bash tools/repo_cleanup.sh {{args}}

# --- Developer experience -------------------------------------------------------------
# Inner loop: recompile every test/example on save (Zig's --watch), without running them
@dev:
    cd framework && zig build check --watch -fincremental --summary new

# Fast inner loop: only the dependency-free core (tokens, sx, icons, models); `just test-fast sx`
@test-fast *filter:
    cd framework && zig build test-core {{ if filter != "" { "-Dtest-filter=" + filter } else { "" } }} --summary all

# Run one test by name substring across every suite: `just test-one "counter"`
@test-one name:
    cd framework && zig build test -Dtest-filter="$1" --summary all

# GPUI-style `el` layer: headless contract tests, then the native counter window
@el:
    cd framework && zig build el-contract --summary all

@el-run:
    zig build el-counter

# Print the cold/edit/warm timings of the main build steps
@bench-build:
    python3 tools/bench_build.py
