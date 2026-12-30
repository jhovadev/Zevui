#!/usr/bin/env bash
# One-shot, evidence-first deduplication for the zevui worktree.
#   bash tools/repo_cleanup.sh            # dry run: prints what would change and why
#   bash tools/repo_cleanup.sh --apply    # performs only the proven-safe removals
# Nothing unique is ever deleted: differing files abort that step; files that exist only in
# a duplicate are migrated into the canonical location first. Never pushes.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
APPLY=0; [[ "${1:-}" == "--apply" ]] && APPLY=1
say() { printf '%s\n' "$*"; }
run() { if (( APPLY )); then "$@"; else say "  would run: $*"; fi; }

say "== 1. initializr/ (stale) vs apps/initializr/ (canonical: vercel.json, justfile, tests)"
if [[ -d initializr && -d apps/initializr ]]; then
  conflicts=0; uniques=()
  while IFS= read -r f; do
    rel="${f#initializr/}"
    if [[ ! -e "apps/initializr/$rel" ]]; then uniques+=("$rel")
    elif ! cmp -s "$f" "apps/initializr/$rel"; then say "  DIFFERS: $rel"; conflicts=$((conflicts+1)); fi
  done < <(git ls-files initializr; git ls-files --others --exclude-standard initializr)
  say "  unique-to-initializr: ${#uniques[@]}  differing: $conflicts"
  if (( conflicts == 0 )); then
    for rel in "${uniques[@]}"; do run mkdir -p "apps/initializr/$(dirname "$rel")"; run cp -p "initializr/$rel" "apps/initializr/$rel"; done
    run git rm -r -q --ignore-unmatch initializr; run rm -rf initializr
  else say "  SKIPPED: resolve the differing files manually (nothing removed)."; fi
else say "  nothing to do"; fi

say "== 2. packages/zevui-cli/registry-bundle.json (duplicate of src/registry-bundle.json)"
b=packages/zevui-cli/registry-bundle.json; e=packages/zevui-cli/src/registry-bundle.json
if [[ -f $b && -f $e ]]; then
  if cmp -s "$b" "$e"; then run git rm -q "$b"; else say "  DIFFERS: regenerate with: node packages/zevui-cli/scripts/build-registry.mjs, then rerun"; fi
elif [[ -f $b && ! -f $e ]]; then run git mv "$b" "$e"
else say "  nothing to do"; fi

say "== 3. SKILL.md triplicate -> skills/ canonical + .agents symlink + npm copy"
for f in skills/zevui-components/SKILL.md .agents/skills/zevui-components/SKILL.md packages/zevui-cli/SKILL.md; do
  [[ -f $f ]] && say "  $(sha256sum "$f" | cut -c1-12)  $f"
done
run python3 tools/sync_skills.py --write
run git add -A skills .agents/skills packages/zevui-cli/SKILL.md

say "== 4. tests/kit-isolation-results.txt (mutable report -> zig-out/, ignored)"
if git ls-files --error-unmatch tests/kit-isolation-results.txt >/dev/null 2>&1; then
  run git rm -q --cached tests/kit-isolation-results.txt; run rm -f tests/kit-isolation-results.txt
else say "  nothing to do"; fi

say "== 5. external repos must stay siblings"
for d in zstack zlucide framework/zstack framework/zlucide; do
  [[ -e $d ]] && { say "  ERROR: $d exists inside zevui; move it next to the repo (../$(basename "$d"))"; exit 1; }
done
say "  ok: no vendored zstack/ or zlucide/"

say "== 6. root clutter (report only; references found by git grep)"
for p in dist testdata templates addons vercel.json; do
  [[ -e $p ]] || continue
  n=$(git grep -l -- "$p" -- ':!*.lock' ':!'"$p" 2>/dev/null | wc -l | tr -d ' ')
  say "  $p: referenced by $n tracked file(s)"
done
(( APPLY )) || say "Dry run only. Re-run with --apply."
