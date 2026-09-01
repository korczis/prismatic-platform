#!/bin/sh
# Smoke tests for scripts/hooks/log-user-prompt.sh (Claude Code
# UserPromptSubmit adapter). Uses a throwaway git repository as
# CLAUDE_PROJECT_DIR with a copy of the real prompt-log inside it; the real
# prismatic repository state is never touched.
set -eu

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

# shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
project_root=$(CDPATH= cd -- "$script_dir/.." && pwd)
hook=$project_root/scripts/hooks/log-user-prompt.sh
tmp_root=$(mktemp -d "${TMPDIR:-/tmp}/prismatic ai-protocol.XXXXXX")
trap 'rm -rf "$tmp_root"' EXIT HUP INT TERM

fail() {
  echo "test-claude-prompt-hook: $*" >&2
  exit 1
}

# The adapter needs jq to decode the hook payload; without it the hook fails
# open by design, so on a jq-less machine (some CI images) this test skips
# loudly instead of failing a gate the hook itself would not fail.
if ! command -v jq >/dev/null 2>&1; then
  echo "test-claude-prompt-hook: SKIPPED (jq not installed; hook fails open without it)"
  exit 0
fi

record_count() {
  find "$1/.ai/history/prompts" -type f -name '*.md' 2>/dev/null | wc -l | tr -d ' '
}

repo=$tmp_root/repository
mkdir -p "$repo/scripts"
git -C "$repo" init -q
git -C "$repo" config user.name "Claude Hook Test"
git -C "$repo" config user.email "claude-hook@example.invalid"
git -C "$repo" commit -q --allow-empty -m "test: initialize fixture"
cp "$project_root/scripts/prompt-log" "$repo/scripts/prompt-log"
chmod +x "$repo/scripts/prompt-log"

stdout=$tmp_root/stdout
stderr=$tmp_root/stderr
generic='prompt-provenance hook: prompt was not recorded'

payload='{"hook_event_name":"UserPromptSubmit","session_id":"hook-session-1","cwd":"/tmp",'
# shellcheck disable=SC2016 # the fixture must carry literal $HOME/$(whoami)/backticks
payload=$payload'"prompt":"Czech: žluťoučký\n\"$HOME\"; $(whoami) `hostname` && *"}'
# shellcheck disable=SC2016 # the fixture must carry literal $HOME/$(whoami)/backticks
expected='Czech: žluťoučký
"$HOME"; $(whoami) `hostname` && *'

status=0
printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$repo" "$hook" >"$stdout" 2>"$stderr" || status=$?
test "$status" = 0 || fail "successful hook must exit 0, got $status"
test ! -s "$stdout" || fail "successful hook wrote to stdout"
test ! -s "$stderr" || fail "successful hook wrote to stderr"
test "$(record_count "$repo")" = 1 || fail "successful hook did not create exactly one record"
entry=$(find "$repo/.ai/history/prompts" -type f -name '*.md')
stored=$(awk '/^---$/ { d++; next } d >= 2 { print }' "$entry")
test "$stored" = "$expected" || fail "stored body is not byte-exact"
grep -F 'client: "claude-code"' "$entry" >/dev/null || fail "claude-code client metadata missing"
grep -F 'session_id: "hook-session-1"' "$entry" >/dev/null || fail "session metadata missing"

status=0
printf 'not-json' | CLAUDE_PROJECT_DIR="$repo" "$hook" >"$stdout" 2>"$stderr" || status=$?
test "$status" = 0 || fail "malformed JSON must exit 0, got $status"
test ! -s "$stdout" || fail "malformed JSON wrote to stdout"
test "$(cat "$stderr")" = "$generic" || fail "malformed JSON stderr is not exactly the generic message"
if grep -F 'not-json' "$stderr" >/dev/null; then
  fail "malformed JSON hook echoed its input"
fi
test "$(record_count "$repo")" = 1 || fail "malformed JSON created a record"

status=0
printf '%s' '{"hook_event_name":"PreToolUse","prompt":"x"}' |
  CLAUDE_PROJECT_DIR="$repo" "$hook" >"$stdout" 2>"$stderr" || status=$?
test "$status" = 0 || fail "wrong hook event must exit 0, got $status"
test ! -s "$stdout" || fail "wrong hook event wrote to stdout"
test "$(cat "$stderr")" = "$generic" || fail "wrong hook event stderr is not the generic message"
test "$(record_count "$repo")" = 1 || fail "wrong hook event created a record"

status=0
printf '%s' '{"hook_event_name":"UserPromptSubmit","session_id":"s1"}' |
  CLAUDE_PROJECT_DIR="$repo" "$hook" >"$stdout" 2>"$stderr" || status=$?
test "$status" = 0 || fail "missing prompt field must exit 0, got $status"
test ! -s "$stdout" || fail "missing prompt field wrote to stdout"
test "$(cat "$stderr")" = "$generic" || fail "missing prompt stderr is not the generic message"
test "$(record_count "$repo")" = 1 || fail "missing prompt field created a record"

non_git=$tmp_root/not-a-repository
mkdir -p "$non_git/scripts"
cp "$project_root/scripts/prompt-log" "$non_git/scripts/prompt-log"
chmod +x "$non_git/scripts/prompt-log"
status=0
printf '%s' "$payload" | CLAUDE_PROJECT_DIR="$non_git" "$hook" >"$stdout" 2>"$stderr" || status=$?
test "$status" = 0 || fail "persistence failure must exit 0, got $status"
test ! -s "$stdout" || fail "persistence failure wrote to stdout"
test "$(cat "$stderr")" = "$generic" || fail "persistence failure stderr is not the generic message"

echo "claude-prompt-hook smoke tests passed"
