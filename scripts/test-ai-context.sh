#!/bin/sh
# Smoke tests for scripts/ai-context. Everything runs against throwaway temp
# repositories under $tmp_root (its name deliberately contains a space to
# catch quoting bugs); the real prismatic repository is never touched.
set -eu

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
helper=$script_dir/ai-context
tmp_parent=${TMPDIR:-/tmp}
tmp_root=$(mktemp -d "${tmp_parent%/}/prismatic ai-protocol.XXXXXX")
tmp_root=$(CDPATH='' cd -- "$tmp_root" && pwd -P)
trap 'rm -rf "$tmp_root"' EXIT HUP INT TERM

fail() {
  echo "test-ai-context: $*" >&2
  exit 1
}

assert_contains() {
  output=$1
  expected=$2
  printf '%s\n' "$output" | grep -F "$expected" >/dev/null ||
    fail "expected output to contain: $expected"
}

repo=$tmp_root/repository
mkdir -p "$repo"
git -C "$repo" init -q
git -C "$repo" config user.name "AI Context Test"
git -C "$repo" config user.email "ai-context@example.invalid"
git -C "$repo" commit -q --allow-empty -m "test: initialize fixture"
git -C "$repo" checkout -q -b feature/session

# Missing .ai is a valid empty state, and nested invocation still discovers
# the actual repository root.
mkdir -p "$repo/path with spaces/nested"
output=$(cd "$repo/path with spaces/nested" && "$helper")
assert_contains "$output" "Repository: $repo"
assert_contains "$output" "Branch: feature/session"
assert_contains "$output" "HEAD: $(git -C "$repo" rev-parse HEAD)"
assert_contains "$output" "Current context: none"
assert_contains "$output" "No relevant handover found."
assert_contains "$output" "Newest session-context note: none"
assert_contains "$output" "Run ./scripts/handover resolve"

# Discovery uses the branch key and does not select an unrelated globally
# newer-looking handover. The session-context bridge reports the newest note.
mkdir -p "$repo/.ai/handovers" "$repo/.ai/context"
mkdir -p "$repo/.claude/session-context"
touch "$repo/.ai/context/current.md"
touch "$repo/.ai/handovers/20990101T000000Z--other-branch--deadbee.md"
touch "$repo/.ai/handovers/20260825T120000Z--feature-session--$(git -C "$repo" rev-parse --short HEAD).md"
touch "$repo/.claude/session-context/2026-08-31-example-note.md"
output=$(cd "$repo" && "$helper")
assert_contains "$output" "Current context: .ai/context/current.md"
assert_contains "$output" ".ai/handovers/20260825T120000Z--feature-session--"
assert_contains "$output" "Newest session-context note: .claude/session-context/2026-08-31-example-note.md"
if printf '%s\n' "$output" | grep -F "other-branch" >/dev/null; then
  fail "unrelated branch handover was reported as relevant"
fi

# Detached HEAD is explicit rather than an empty or misleading branch.
git -C "$repo" checkout -q --detach
output=$(cd "$repo" && "$helper")
assert_contains "$output" "Branch: DETACHED"
assert_contains "$output" "Branch key: DETACHED"

# A second worktree resolves its own path and branch.
git -C "$repo" checkout -q feature/session
peer=$tmp_root/peer-worktree
git -C "$repo" worktree add -q -b feature/peer "$peer"
output=$(cd "$peer" && "$helper")
assert_contains "$output" "Repository: $peer"
assert_contains "$output" "Worktree: $peer"
assert_contains "$output" "Branch: feature/peer"

# Hook installation is reported, since docs claiming enforcement are only
# true once core.hooksPath points at .githooks.
output=$(cd "$repo" && "$helper")
assert_contains "$output" "Git hooks: NOT installed"
assert_contains "$output" "run: git config core.hooksPath .githooks"
git -C "$repo" config core.hooksPath .githooks
output=$(cd "$repo" && "$helper")
assert_contains "$output" "Git hooks: installed"

# Outside Git, failure is concise and has a meaningful non-zero exit.
non_git=$tmp_root/not-a-repository
mkdir -p "$non_git"
rc=0
(cd "$non_git" && "$helper" >output 2>error) || rc=$?
[ "$rc" -eq 2 ] || fail "non-Git invocation should exit 2, got $rc"
grep -F "not inside a Git worktree" "$non_git/error" >/dev/null ||
  fail "non-Git error message was missing"

echo "ai-context smoke tests passed"
