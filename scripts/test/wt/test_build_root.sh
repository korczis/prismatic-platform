#!/usr/bin/env bash
# scripts/test/wt/test_build_root.sh — #2077: dev and test builds never share
# one tree. Needs no mix: `mix` is a stub on PATH that prints the build
# variables it was started with, and the substrate is a stub launcher.
#
#   (a) scripts/dev/prismatic-dev drops an inherited MIX_BUILD_PATH (Mix uses
#       it as the final build dir, without the env segment, and ignores
#       MIX_BUILD_ROOT while it is set) and exports MIX_BUILD_ROOT instead;
#   (b) an inherited MIX_BUILD_ROOT is kept (the wt fixture relies on it);
#   (c) in the main checkout the launcher exports no build variable at all;
#   (d) sourcing scripts/worktree-env.sh in a shell that still carries
#       MIX_BUILD_PATH from an older copy leaves it unset;
#   (e) the launcher finds the main checkout from a subdirectory too: git
#       prints a relative --git-common-dir relative to the cwd, not the root;
#   (f) `wt status` counts a build only when <root>/<env>/lib exists: a bare
#       root or a legacy flat <root>/lib stays NEEDS_FULL_VALIDATION (#2131).
set -uo pipefail

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
NC=$'\033[0m'
PASS=0
FAIL=0
ok()    { printf '  %s✓%s %s\n' "$GREEN" "$NC" "$1"; PASS=$((PASS + 1)); }
bad()   { printf '  %s✗%s %s\n' "$RED" "$NC" "$1" >&2; FAIL=$((FAIL + 1)); }
check() { local name="$1"; shift; if "$@"; then ok "$name"; else bad "$name"; fi; }

command -v jq >/dev/null 2>&1 || { echo "jq is required" >&2; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_REPO="$(cd "$SCRIPT_DIR/../../.." && pwd)"

ROOT="$(mktemp -d -t prismatic-wt-build-root-XXXXXX)"
trap 'rm -rf "$ROOT"' EXIT
ROOT="$(cd "$ROOT" && pwd -P)"
MAIN="$ROOT/main"
WT_ID="claude-build-root-20261019-000000"
WT_PATH="$ROOT/worktrees/$WT_ID"

unset MIX_BUILD_PATH MIX_BUILD_ROOT GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE PRISMATIC_DEV_LAUNCHER

git init -q -b main "$MAIN"
git -C "$MAIN" config user.email "test@example.com"
git -C "$MAIN" config user.name "Test"
mkdir -p "$MAIN/scripts/wt" "$MAIN/scripts/dev" "$MAIN/apps/prismatic_dev"
cp "$ORIG_REPO/scripts/wt/lib.sh" "$ORIG_REPO/scripts/wt/operations.sh" \
  "$ORIG_REPO/scripts/wt/lifecycle.sh" "$ORIG_REPO/scripts/wt/wt" "$MAIN/scripts/wt/"
cp "$ORIG_REPO/scripts/dev/prismatic-dev" "$MAIN/scripts/dev/prismatic-dev"
cp "$ORIG_REPO/scripts/worktree-env.sh" "$MAIN/scripts/worktree-env.sh"
chmod +x "$MAIN/scripts/wt/wt" "$MAIN/scripts/dev/prismatic-dev"
echo "# fixture" > "$MAIN/apps/prismatic_dev/README.md"
printf '/tmp/\n/.claude/\n' > "$MAIN/.gitignore"
git -C "$MAIN" add -A
git -C "$MAIN" commit -q -m initial
git -C "$MAIN" worktree add -q -b "wt/claude/build-root" "$WT_PATH"

mkdir -p "$MAIN/.claude/worktrees/active"
jq -n --arg id "$WT_ID" --arg path "$WT_PATH" \
  '{id: $id, path: $path, status: "active", branch: "wt/claude/build-root"}' \
  > "$MAIN/.claude/worktrees/active/$WT_ID.json"

# `mix` stub: report the build variables exactly as the child sees them.
STUB_BIN="$ROOT/bin"
mkdir -p "$STUB_BIN"
cat > "$STUB_BIN/mix" <<'EOF'
#!/usr/bin/env bash
printf 'MIX_BUILD_PATH=%s\n' "${MIX_BUILD_PATH-<unset>}"
printf 'MIX_BUILD_ROOT=%s\n' "${MIX_BUILD_ROOT-<unset>}"
EOF
chmod +x "$STUB_BIN/mix"

run_launcher() { # <dir> [VAR=value ...]
  local dir="$1"; shift
  (cd "$dir" && env "$@" PATH="$STUB_BIN:$PATH" "$dir/scripts/dev/prismatic-dev" dev.env)
}
value_of() { printf '%s\n' "$2" | sed -n "s/^$1=//p"; }

EXPECTED_ROOT="$MAIN/tmp/worktrees/$WT_ID/_build"

echo "── (a) launcher drops an inherited MIX_BUILD_PATH ──"
ERR="$ROOT/launcher.err"
OUT="$(run_launcher "$WT_PATH" MIX_BUILD_PATH=/stale/flat/_build 2>"$ERR")"
check "launcher exits 0" [ $? -eq 0 ]
check "child sees no MIX_BUILD_PATH" [ "$(value_of MIX_BUILD_PATH "$OUT")" == "<unset>" ]
check "child gets MIX_BUILD_ROOT=<main>/tmp/worktrees/<id>/_build" \
  [ "$(value_of MIX_BUILD_ROOT "$OUT")" == "$EXPECTED_ROOT" ]
check "launcher names the dropped value on stderr" grep -q 'ignoring inherited MIX_BUILD_PATH=/stale/flat/_build' "$ERR"

OUT="$(run_launcher "$WT_PATH" 2>"$ERR")"
check "no inherited value: MIX_BUILD_ROOT derived, MIX_BUILD_PATH unset" \
  [ "$(value_of MIX_BUILD_ROOT "$OUT")|$(value_of MIX_BUILD_PATH "$OUT")" == "$EXPECTED_ROOT|<unset>" ]
check "no inherited value: nothing on stderr" [ ! -s "$ERR" ]

echo "── (b) launcher keeps an inherited MIX_BUILD_ROOT ──"
OUT="$(run_launcher "$WT_PATH" MIX_BUILD_ROOT=/warm/root 2>/dev/null)"
check "inherited MIX_BUILD_ROOT reaches mix unchanged" [ "$(value_of MIX_BUILD_ROOT "$OUT")" == "/warm/root" ]
check "and MIX_BUILD_PATH stays unset" [ "$(value_of MIX_BUILD_PATH "$OUT")" == "<unset>" ]

echo "── (c) main checkout: default _build, no build variable ──"
OUT="$(run_launcher "$MAIN" MIX_BUILD_PATH=/stale/flat/_build 2>/dev/null)"
check "main: MIX_BUILD_PATH dropped" [ "$(value_of MIX_BUILD_PATH "$OUT")" == "<unset>" ]
check "main: MIX_BUILD_ROOT not invented" [ "$(value_of MIX_BUILD_ROOT "$OUT")" == "<unset>" ]

echo "── (d) worktree-env.sh unsets a MIX_BUILD_PATH the shell inherited ──"
# Substrate stub: answers `dev.env --export` the way Prismatic.Dev.Env does.
SUBSTRATE="$ROOT/substrate"
cat > "$SUBSTRATE" <<EOF
#!/usr/bin/env bash
cat <<LINES
export PRISMATIC_WORKTREE_ID=$WT_ID
export PRISMATIC_WORKTREE_BRANCH=wt/claude/build-root
export PRISMATIC_LOG_DIR=$MAIN/tmp/worktrees/$WT_ID/logs
export PRISMATIC_TMP_DIR=$MAIN/tmp/worktrees/$WT_ID
export PRISMATIC_CACHE_DIR=$MAIN/tmp/worktrees/$WT_ID/cache
export MIX_BUILD_ROOT=$EXPECTED_ROOT
export PHX_PORT=4555
LINES
EOF
chmod +x "$SUBSTRATE"
FACADE_OUT="$(cd "$WT_PATH" && MIX_BUILD_PATH=/stale/flat/_build PRISMATIC_DEV_LAUNCHER="$SUBSTRATE" \
  bash -c 'source scripts/worktree-env.sh >/dev/null 2>&1 || exit 9
           printf "%s|%s" "${MIX_BUILD_PATH-<unset>}" "${MIX_BUILD_ROOT-<unset>}"')"
check "facade sourced successfully" [ -n "$FACADE_OUT" ]
check "facade leaves MIX_BUILD_PATH unset" [ "${FACADE_OUT%%|*}" == "<unset>" ]
check "facade exports MIX_BUILD_ROOT from the substrate" [ "${FACADE_OUT#*|}" == "$EXPECTED_ROOT" ]
check "facade created the build root" [ -d "$EXPECTED_ROOT" ]

echo "── (e) launcher started from a subdirectory ──"
OUT="$(cd "$MAIN/apps/prismatic_dev" && env PATH="$STUB_BIN:$PATH" \
  "$MAIN/scripts/dev/prismatic-dev" dev.env 2>"$ERR")"
check "main subdirectory: launcher exits 0" [ $? -eq 0 ]
check "main subdirectory: still the main checkout, no MIX_BUILD_ROOT" \
  [ "$(value_of MIX_BUILD_ROOT "$OUT")" == "<unset>" ]
mkdir -p "$WT_PATH/apps/prismatic_dev"
OUT="$(cd "$WT_PATH/apps/prismatic_dev" && env PATH="$STUB_BIN:$PATH" \
  "$WT_PATH/scripts/dev/prismatic-dev" dev.env 2>"$ERR")"
check "worktree subdirectory: MIX_BUILD_ROOT derived as from the root" \
  [ "$(value_of MIX_BUILD_ROOT "$OUT")" == "$EXPECTED_ROOT" ]

echo "── (f) wt status: built means <root>/<env>/lib, not the root alone (#2131) ──"
# A bare build root (the facade creates it in (d)) or a legacy flat <root>/lib
# from before #2077 is not a build Mix reuses: the next compile is cold, so the
# state must stay NEEDS_FULL_VALIDATION instead of reading as built.
state_now() {
  (cd "$WT_PATH" && env -i PATH="$PATH" HOME="$HOME" "$MAIN/scripts/wt/wt" status --no-fingerprint \
    --format json 2>/dev/null | jq -r '"\(.state)|\(.build.exists)"')
}
rm -rf "$EXPECTED_ROOT"
check "no build root ⇒ NEEDS_FULL_VALIDATION, build.exists false" \
  [ "$(state_now)" == "NEEDS_FULL_VALIDATION|false" ]
mkdir -p "$EXPECTED_ROOT"
check "a bare build root ⇒ still NEEDS_FULL_VALIDATION" \
  [ "$(state_now)" == "NEEDS_FULL_VALIDATION|false" ]
mkdir -p "$EXPECTED_ROOT/lib/fixture_app/ebin"
check "a legacy flat <root>/lib ⇒ still NEEDS_FULL_VALIDATION" \
  [ "$(state_now)" == "NEEDS_FULL_VALIDATION|false" ]
mkdir -p "$EXPECTED_ROOT/test/lib"
check "<root>/test/lib ⇒ built: STALE until evidence exists" [ "$(state_now)" == "STALE|true" ]
rm -rf "$EXPECTED_ROOT/test"
mkdir -p "$EXPECTED_ROOT/dev/lib"
check "<root>/dev/lib ⇒ built: STALE until evidence exists" [ "$(state_now)" == "STALE|true" ]
TEXT_OUT="$(cd "$WT_PATH" && env -i PATH="$PATH" HOME="$HOME" "$MAIN/scripts/wt/wt" status --no-fingerprint 2>/dev/null)"
check "text output reports the env build tree" \
  bash -c 'printf "%s\n" "$1" | grep -q "^Build path: .*(exists, "' _ "$TEXT_OUT"
rm -rf "$EXPECTED_ROOT/dev"
TEXT_OUT="$(cd "$WT_PATH" && env -i PATH="$PATH" HOME="$HOME" "$MAIN/scripts/wt/wt" status --no-fingerprint 2>/dev/null)"
check "text output says no env build tree when only the root exists" \
  bash -c 'printf "%s\n" "$1" | grep -q "^Build path: .*(no <env>/lib build tree yet)"' _ "$TEXT_OUT"

printf '\nbuild-root summary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" == "0" ]]
