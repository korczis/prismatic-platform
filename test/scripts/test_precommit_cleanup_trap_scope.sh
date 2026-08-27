#!/usr/bin/env bash
# Regression: the pre-commit dispatcher's EXIT/INT/TERM cleanup trap must
# only kill its own descendant processes, never an unrelated process
# elsewhere on the machine that happens to match the same command-line
# pattern.
#
# The trap used to run `pkill -KILL -f "mix credo --strict"` unconditionally.
# `pkill -f` matches by command-line substring across the WHOLE process
# table — it is not limited to this hook's own descendants, unlike the
# `pkill -P "$HOOK_PID"` line beside it (correctly scoped by parent PID).
# With more than one commit's pre-commit hook running concurrently
# (multiple worktrees, multiple sessions on the same machine — the ordinary
# case under this repo's Worktree OS doctrine), any ONE hook's exit killed
# every OTHER in-flight `mix credo --strict` system-wide, including one
# belonging to a different, still-legitimate commit. That commit's own
# hook then died silently seconds into Layer 2 with no error message.
#
# A leaked GIT_DIR overrides discovery and survives `cd`; this suite builds
# a real disposable repo, so it must never inherit one.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DISPATCHER_SRC="$PROJECT_ROOT/.githooks/pre-commit"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

TMP_REPO=""
BYSTANDER_PID=""
CHILD_MARKER=""
GRAND_MARKER=""
cleanup() {
  [[ -n "$BYSTANDER_PID" ]] && kill -KILL "$BYSTANDER_PID" 2>/dev/null
  [[ -n "$BYSTANDER_PID" ]] && wait "$BYSTANDER_PID" 2>/dev/null
  [[ -n "$TMP_REPO" && -d "$TMP_REPO" ]] && rm -rf "$TMP_REPO"
  [[ -n "$CHILD_MARKER" && -f "$CHILD_MARKER" ]] && rm -f "$CHILD_MARKER"
  [[ -n "$GRAND_MARKER" && -f "$GRAND_MARKER" ]] && rm -f "$GRAND_MARKER"
  return 0
}
trap cleanup EXIT

printf '\n🛡️  pre-commit cleanup trap · scoped to its own descendants only\n\n'

[[ -f "$DISPATCHER_SRC" ]] || { printf '❌ not found: %s\n' "$DISPATCHER_SRC"; exit 1; }

# ==========================================================================
printf '── A. an unrelated process matching the old pattern survives ──\n'
# ==========================================================================
TMP_REPO="$(mktemp -d)"
(
  cd "$TMP_REPO" || exit 1
  git init -q
  git config user.email "test@example.com"
  git config user.name "Test"
  git config core.hooksPath .githooks
  mkdir -p .githooks
  cp "$DISPATCHER_SRC" .githooks/pre-commit
  chmod +x .githooks/pre-commit
  echo "test" >README.md
  git add README.md
)

# A process whose command line contains the exact substring the old trap
# searched for, standing in for a concurrent, unrelated commit's real
# `mix credo --strict` child. `bash -c '<script>' <arg0> <argN>` puts every
# argument after the script body into that bash's own argv, visible in
# `ps`/`pgrep -f`. The script body must NOT be a single simple command
# (e.g. plain `sleep 300`) — bash tail-call execs a lone final command,
# replacing the process image and losing the original argv from view; a
# loop keeps bash itself running so its full command line (marker
# included) stays visible throughout.
bash -c 'while true; do sleep 1; done' bash "mix credo --strict" &
BYSTANDER_PID=$!
sleep 0.3

(cd "$TMP_REPO" && SKIP_PRECOMMIT_LAYER2=1 git commit -q -m "test commit" >/dev/null 2>&1)

if kill -0 "$BYSTANDER_PID" 2>/dev/null; then
  pass "unrelated 'mix credo --strict' process survived the cleanup trap"
else
  fail "unrelated process was killed by the cleanup trap — pkill -f is still unscoped"
fi

rm -rf "$TMP_REPO"
TMP_REPO=""

# ==========================================================================
printf '\n── B. the hook'"'"'s own child process still does not leak ──\n'
# ==========================================================================
# Companion to A: the scoped `pkill -P "$HOOK_PID"` still does its
# documented job — a real child of the hook itself does not survive the
# hook's own exit. A dispatcher variant spawns a real child before its
# early exit so the trap has something of its own to reap.
TMP_REPO="$(mktemp -d)"
CHILD_MARKER="$(mktemp)"
(
  cd "$TMP_REPO" || exit 1
  git init -q
  git config user.email "test@example.com"
  git config user.name "Test"
  git config core.hooksPath .githooks
  mkdir -p .githooks
  {
    echo '#!/bin/bash'
    echo 'HOOK_PID=$$'
    echo 'cleanup_descendants() { pkill -KILL -P "$HOOK_PID" 2>/dev/null || true; }'
    echo 'trap cleanup_descendants EXIT INT TERM'
    echo "sleep 300 > /dev/null 2>&1 & echo \$! > '$CHILD_MARKER'"
    echo 'exit 0'
  } >.githooks/pre-commit
  chmod +x .githooks/pre-commit
  echo "test" >README.md
  git add README.md
)

(cd "$TMP_REPO" && git commit -q -m "test commit" >/dev/null 2>&1)

CHILD_PID="$(cat "$CHILD_MARKER" 2>/dev/null || true)"
if [[ -n "$CHILD_PID" ]] && kill -0 "$CHILD_PID" 2>/dev/null; then
  fail "hook's own child process leaked past the hook's exit (pid=$CHILD_PID)"
  kill -KILL "$CHILD_PID" 2>/dev/null
else
  pass "hook's own child process was cleaned up on exit"
fi

rm -rf "$TMP_REPO"
TMP_REPO=""

# ==========================================================================
# ==========================================================================
printf '\n── C. the hook'"'"'s grandchild process does not leak either ──\n'
# ==========================================================================
# Regression for the P2 review finding on c2ff785794: `pkill -P` alone only
# reaches DIRECT children, while `mix check.precommit` spawns credo/test
# BEAMs as grandchildren. The dispatcher's real cleanup_descendants() is
# extracted verbatim from DISPATCHER_SRC (no drift) and must reap the whole
# descendant tree — collected before killing, since killing a parent first
# reparents its children out of pgrep -P's sight.
TMP_REPO="$(mktemp -d)"
CHILD_MARKER="$(mktemp)"
GRAND_MARKER="$(mktemp)"
REAL_CLEANUP="$(sed -n '/^cleanup_descendants()/,/^}$/p' "$DISPATCHER_SRC")"
(
  cd "$TMP_REPO" || exit 1
  git init -q
  git config user.email "test@example.com"
  git config user.name "Test"
  git config core.hooksPath .githooks
  mkdir -p .githooks
  {
    echo '#!/bin/bash'
    echo 'HOOK_PID=$$'
    printf '%s\n' "$REAL_CLEANUP"
    echo 'trap cleanup_descendants EXIT INT TERM'
    echo "bash -c 'sleep 300 > /dev/null 2>&1 & echo \$! > \"$GRAND_MARKER\"; while true; do sleep 1; done' & echo \$! > '$CHILD_MARKER'"
    echo 'sleep 1'
    echo 'exit 0'
  } >.githooks/pre-commit
  chmod +x .githooks/pre-commit
  echo "test" >README.md
  git add README.md
)

(cd "$TMP_REPO" && git commit -q -m "test commit" >/dev/null 2>&1)

GRAND_PID="$(cat "$GRAND_MARKER" 2>/dev/null || true)"
C_PID="$(cat "$CHILD_MARKER" 2>/dev/null || true)"
if [[ -n "$GRAND_PID" ]] && kill -0 "$GRAND_PID" 2>/dev/null; then
  fail "hook's grandchild leaked past exit (pid=$GRAND_PID) — cleanup reaches only direct children"
  kill -KILL "$GRAND_PID" 2>/dev/null
else
  pass "hook's grandchild process was cleaned up on exit"
fi
if [[ -n "$C_PID" ]] && kill -0 "$C_PID" 2>/dev/null; then
  fail "hook's child leaked past exit (pid=$C_PID)"
  kill -KILL "$C_PID" 2>/dev/null
else
  pass "hook's child process was cleaned up on exit"
fi

rm -f "$GRAND_MARKER"; GRAND_MARKER=""
rm -rf "$TMP_REPO"
TMP_REPO=""

printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
