#!/usr/bin/env bash
# Regression (#2072): `mix format --check-formatted` in one checkout reported
# files of a sibling worktree. Mix caches the evaluated apps/* formatters in
# <build>/.mix/cached_dot_formatter with absolute paths and reuses the file on
# mtime alone, so a build directory shared with another checkout makes format
# check that checkout's files and skip this one's.
#
# scripts/dev/format-cache-guard.sh runs before the format check. This test
# builds a real main checkout and a real linked worktree and pins, without
# running mix:
#   - a build directory that belongs to another checkout fails fast (exit 2)
#     and is left untouched;
#   - this checkout's own cache is removed in every env directory;
#   - a build directory outside every checkout is only purged;
#   - a run from a subdirectory resolves the main checkout correctly;
#   - --purge-only skips the ownership check and only purges (the merge-result
#     worktree shares the pushing worktree's build directory by design);
#   - every format-check entry point runs the guard first: .githooks/pre-commit,
#     `just format-check|check|precommit`, the local GitLab quality script, the
#     merge-train jobs, the merge-result gate (before quality-full and on
#     cleanup), `mix dev.validate`'s format_check node and the mix check.*
#     aliases.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GUARD="$PROJECT_ROOT/scripts/dev/format-cache-guard.sh"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }
check() { local name="$1"; shift; if "$@"; then pass "$name"; else fail "$name"; fi; }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY MIX_BUILD_PATH MIX_BUILD_ROOT MIX_ENV MIX_TARGET

printf '\n🧹 format cache guard (#2072)\n\n'

SANDBOX="$(mktemp -d)"
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
MAIN="$SANDBOX/main"
WT_ID="claude-format-guard-20261019-000000"
WT="$SANDBOX/worktrees/$WT_ID"
SIB_ID="claude-sibling-20261019-000000"
SIB="$SANDBOX/worktrees/$SIB_ID"

git init -q -b main "$MAIN"
git -C "$MAIN" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m init
git -C "$MAIN" worktree add -q -b wt/claude/format-guard "$WT"
git -C "$MAIN" worktree add -q -b wt/claude/sibling "$SIB"
mkdir -p "$MAIN/.claude/worktrees/active"
for pair in "$WT_ID:$WT" "$SIB_ID:$SIB"; do
  printf '{\n  "id": "%s",\n  "path": "%s",\n  "status": "active"\n}\n' "${pair%%:*}" "${pair#*:}" \
    > "$MAIN/.claude/worktrees/active/${pair%%:*}.json"
done

plant() { mkdir -p "$1/.mix" && printf 'paths of another checkout' > "$1/.mix/cached_dot_formatter"; }
guard() { # <dir> [VAR=value ...] [guard argument ...]
  local dir="$1" a; shift
  local -a vars=() args=()
  for a in "$@"; do
    if [[ "$a" == *=* ]]; then vars+=("$a"); else args+=("$a"); fi
  done
  (cd "$dir" && env "${vars[@]+"${vars[@]}"}" bash "$GUARD" "${args[@]+"${args[@]}"}")
}

echo "── foreign build directories fail fast ──"
SIB_BUILD="$MAIN/tmp/worktrees/$SIB_ID/_build"
plant "$SIB_BUILD/dev"
guard "$WT" MIX_BUILD_ROOT="$SIB_BUILD" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "worktree with a sibling's MIX_BUILD_ROOT ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]
check "message names the owning worktree" grep -q "worktree '$SIB_ID'" "$SANDBOX/err"
check "message names the inherited variable" grep -q 'MIX_BUILD_ROOT is inherited' "$SANDBOX/err"
check "the sibling's cache is left alone" [ -f "$SIB_BUILD/dev/.mix/cached_dot_formatter" ]

guard "$WT" MIX_BUILD_PATH="$SIB_BUILD" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "worktree with a sibling's MIX_BUILD_PATH ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]

guard "$MAIN" MIX_BUILD_ROOT="$MAIN/tmp/worktrees/$WT_ID/_build" >/dev/null 2>&1; rc=$?
check "main checkout with a worktree's private build root ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]

guard "$WT" MIX_BUILD_PATH="$MAIN/_build/dev" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "worktree with the main checkout's _build ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]
check "message names the main checkout" grep -q "the main checkout $MAIN" "$SANDBOX/err"

guard "$WT" MIX_BUILD_PATH="$SIB/_build/dev" >/dev/null 2>&1; rc=$?
check "worktree with a sibling checkout's own _build ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]

echo "── this checkout's cache is removed ──"
OWN_ROOT="$MAIN/tmp/worktrees/$WT_ID/_build"
plant "$OWN_ROOT/dev"
plant "$OWN_ROOT/test"
guard "$WT" MIX_BUILD_ROOT="$OWN_ROOT" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "own private build root ⇒ exit 0 (rc=$rc)" [ "$rc" -eq 0 ]
check "dev cache removed" [ ! -e "$OWN_ROOT/dev/.mix/cached_dot_formatter" ]
check "test cache removed" [ ! -e "$OWN_ROOT/test/.mix/cached_dot_formatter" ]
check "removals are reported" grep -q "removed $OWN_ROOT/dev/.mix/cached_dot_formatter" "$SANDBOX/err"

plant "$MAIN/_build/dev"
guard "$MAIN" >/dev/null 2>&1; rc=$?
check "main checkout, default _build ⇒ exit 0 (rc=$rc)" [ "$rc" -eq 0 ]
check "main checkout's own cache removed" [ ! -e "$MAIN/_build/dev/.mix/cached_dot_formatter" ]

plant "$WT/_build/dev"
guard "$WT/." >/dev/null 2>&1; rc=$?
check "worktree, default <worktree>/_build ⇒ exit 0 (rc=$rc)" [ "$rc" -eq 0 ]
check "worktree's own default cache removed" [ ! -e "$WT/_build/dev/.mix/cached_dot_formatter" ]

guard "$WT" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "nothing to remove ⇒ exit 0, silent (rc=$rc)" bash -c '[[ "$1" -eq 0 && ! -s "$2" ]]' _ "$rc" "$SANDBOX/err"

echo "── a build outside every checkout is only purged ──"
OUTSIDE="$SANDBOX/elsewhere/_build"
plant "$OUTSIDE"
guard "$WT" MIX_BUILD_PATH="$OUTSIDE" >/dev/null 2>&1; rc=$?
check "external MIX_BUILD_PATH ⇒ exit 0 (rc=$rc)" [ "$rc" -eq 0 ]
check "external cache removed" [ ! -e "$OUTSIDE/.mix/cached_dot_formatter" ]

echo "── a run from a subdirectory ──"
# A relative --git-common-dir is relative to the cwd; resolving it against the
# toplevel sent the main checkout to <root>/../../.git/.. (wrong or absent).
mkdir -p "$MAIN/apps/web" "$WT/apps/web"
guard "$MAIN/apps/web" MIX_BUILD_ROOT="$SIB_BUILD" >/dev/null 2>"$SANDBOX/err"; rc=$?
check "main checkout subdirectory with a sibling's build root ⇒ exit 2 (rc=$rc)" [ "$rc" -eq 2 ]
check "subdirectory run still names the owning worktree" grep -q "worktree '$SIB_ID'" "$SANDBOX/err"
plant "$OWN_ROOT/dev"
guard "$WT/apps/web" MIX_BUILD_ROOT="$OWN_ROOT" >/dev/null 2>&1; rc=$?
check "worktree subdirectory with its own build root ⇒ exit 0 and purged (rc=$rc)" \
  bash -c '[[ "$1" -eq 0 && ! -e "$2" ]]' _ "$rc" "$OWN_ROOT/dev/.mix/cached_dot_formatter"

echo "── --purge-only ──"
plant "$SIB_BUILD/dev"
plant "$SIB_BUILD/test"
guard "$WT" MIX_BUILD_ROOT="$SIB_BUILD" --purge-only >/dev/null 2>&1; rc=$?
check "--purge-only with a sibling's build root ⇒ exit 0 (rc=$rc)" [ "$rc" -eq 0 ]
check "--purge-only removed every env's cache there" \
  bash -c '[[ ! -e "$1/dev/.mix/cached_dot_formatter" && ! -e "$1/test/.mix/cached_dot_formatter" ]]' _ "$SIB_BUILD"
plant "$OUTSIDE"
guard "$SANDBOX" MIX_BUILD_PATH="$OUTSIDE" --purge-only >/dev/null 2>&1; rc=$?
check "--purge-only outside any checkout still purges MIX_BUILD_PATH (rc=$rc)" \
  bash -c '[[ "$1" -eq 0 && ! -e "$2" ]]' _ "$rc" "$OUTSIDE/.mix/cached_dot_formatter"
guard "$WT" --bogus >/dev/null 2>&1; rc=$?
check "unknown argument ⇒ usage error 64 (rc=$rc)" [ "$rc" -eq 64 ]

echo "── callers run the guard before the format check ──"
# Line of the first match of $2 in $1 (0 when absent).
line_of() { grep -n -m1 -F -- "$2" "$1" | cut -d: -f1 || true; }
HOOK="$PROJECT_ROOT/.githooks/pre-commit"
g="$(line_of "$HOOK" 'scripts/dev/format-cache-guard.sh')"
m="$(line_of "$HOOK" 'mix check.precommit 2>&1')"
check "pre-commit runs the guard before mix check.precommit (guard=${g:-none} mix=${m:-none})" \
  bash -c '[[ -n "$1" && -n "$2" && "$1" -lt "$2" ]]' _ "$g" "$m"
RECIPE="$(awk '/^format-check:/{on=1; next} on && /^[^ \t]/{exit} on' "$PROJECT_ROOT/justfile")"
check "just format-check runs the guard before mix format" \
  bash -c 'printf "%s\n" "$1" | grep -n -e format-cache-guard -e "mix format" | head -1 | grep -q format-cache-guard' _ "$RECIPE"
# Recipe body of `just <name>`: the guard must come before the first mix call.
recipe_guarded() {
  awk -v r="^$1:" '$0 ~ r {on=1; next} on && /^[^ \t]/ {exit} on' "$PROJECT_ROOT/justfile" \
    | grep -e format-cache-guard -e 'mix ' | head -1 | grep -q format-cache-guard
}
check "just check runs the guard before mix check.fast" recipe_guarded check
check "just precommit runs the guard before mix check.precommit" recipe_guarded precommit
LGQ="$PROJECT_ROOT/scripts/ci/local-gitlab-quality.sh"
check "local GitLab quality:format runs the guard before mix format" \
  grep -q 'run_or_skip "quality:format" "bash scripts/dev/format-cache-guard.sh && mix format --check-formatted"' "$LGQ"
check "local GitLab quality:precommit runs the guard before mix check.precommit" \
  grep -q 'run_or_skip "quality:precommit" "bash scripts/dev/format-cache-guard.sh && mix check.precommit"' "$LGQ"
# Each merge-train job: the guard line precedes its format-checking line.
MT="$PROJECT_ROOT/.gitlab-ci/merge-trains.yml"
for pair in 'merge_train:fast_check:|mix format --check-formatted' 'merge_train:full_validation:|mix check.precommit'; do
  job="${pair%%|*}"; cmd="${pair#*|}"
  body="$(awk -v j="^$job" '$0 ~ j {on=1; next} on && /^[^ #]/ {exit} on' "$MT")"
  check "$job runs the guard before '$cmd'" \
    bash -c 'printf "%s\n" "$1" | grep -F -e format-cache-guard -e "$2" | head -1 | grep -q format-cache-guard' _ "$body" "$cmd"
done
QMR="$PROJECT_ROOT/scripts/ci/quality-merge-result.sh"
p="$(grep -n -m1 '^purge_shared_format_cache$' "$QMR" | cut -d: -f1)"
q="$(grep -n -m1 'bash "$CANONICAL_SCRIPT"' "$QMR" | cut -d: -f1)"
check "merge-result gate purges the shared cache before quality-full (purge=${p:-none} run=${q:-none})" \
  bash -c '[[ -n "$1" && -n "$2" && "$1" -lt "$2" ]]' _ "$p" "$q"
CLEANUP="$(awk 'index($0, "cleanup_merge_wt() {") == 1 {on=1; next} on && /^}/ {exit} on' "$QMR")"
check "merge-result gate purges the shared cache on cleanup" \
  bash -c 'printf "%s\n" "$1" | grep -q "^  purge_shared_format_cache$"' _ "$CLEANUP"
check "merge-result purge uses --purge-only" grep -q 'format-cache-guard.sh --purge-only' "$QMR"
check "mix dev.validate format_check node runs the guard first" \
  grep -q '"bash scripts/dev/format-cache-guard.sh --purge-only && mix format --check-formatted"' \
  "$PROJECT_ROOT/apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex"
# mix aliases: inside each check.* list, a guard step precedes the format step.
for alias in check.fast check.common check.strict; do
  body="$(awk -v a="\"$alias\": [" 'index($0, a) {on=1; next} on && /^ *\],?$/ {exit} on' "$PROJECT_ROOT/mix.exs")"
  check "mix $alias purges the format cache before format --check-formatted" \
    bash -c 'printf "%s\n" "$1" | grep -e format-cache-guard -e "\"format --check-formatted\"" | head -1 | grep -q format-cache-guard' _ "$body"
done

printf '\nformat cache guard: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
