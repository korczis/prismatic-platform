#!/bin/sh
# Smoke tests for scripts/handover (.ai/ session-continuity protocol).
# Everything runs in throwaway repositories under $tmp_root; the only real
# repository interaction is a read-only ignore-polarity assertion.
set -eu

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
project_root=$(CDPATH='' cd -- "$script_dir/.." && pwd)
helper=$script_dir/handover
tmp_parent=${TMPDIR:-/tmp}
# Deliberate space in the directory name to catch quoting bugs.
tmp_root=$(mktemp -d "${tmp_parent%/}/prismatic ai-protocol.XXXXXX")
trap 'rm -rf "$tmp_root"' EXIT HUP INT TERM

# Keep fixture git hermetic: no user hooks, signing, or global ignores.
GIT_CONFIG_GLOBAL=/dev/null
GIT_CONFIG_SYSTEM=/dev/null
export GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM

fail() {
  echo "test-handover: $*" >&2
  exit 1
}

repo=$tmp_root/repository
mkdir -p "$repo"
git -C "$repo" init -q -b main
git -C "$repo" config user.name "Handover Test"
git -C "$repo" config user.email "handover@example.invalid"
git -C "$repo" commit -q --allow-empty -m "test: initialize fixture"

body='# Objective

Port the session-continuity writer to plain shell.

# Current State

Writer and resolver run without Mix.

# Completed

- Smoke fixture prepared.

# Decisions

Git remains the authority over every record.

# Files Changed

None in this fixture.

# Verification

test-handover.sh drives the shared helper.

# Known Failures / Risks

None known.

# Open Work

Resolve this record from a fresh invocation.

# Recommended Next Action

Run the resolver and compare Git state.'

# 1. An empty body is rejected and nothing is written.
if err_out=$("$helper" write --repository "$repo" </dev/null 2>&1); then
  fail "empty body was accepted"
fi
printf '%s\n' "$err_out" | grep -F 'handover: handover body is empty' >/dev/null ||
  fail "empty-body error message changed"
test ! -e "$repo/.ai/handovers" || fail "rejected write still created the handover directory"

# 2. A body without Current State content is rejected and names the section.
partial='# Objective

Only the objective is filled in.

# Current State
'
if err_out=$(printf '%s' "$partial" | "$helper" write --repository "$repo" 2>&1); then
  fail "body without Current State content was accepted"
fi
printf '%s\n' "$err_out" | grep -F 'missing content in: Current State' >/dev/null ||
  fail "missing-section error does not name Current State"

# 3. A valid write on a clean tree publishes a well-named record.
path1=$(printf '%s' "$body" | "$helper" write --repository "$repo" --client claude-code \
  --session-id S-1 --task-id COLD-1)
test -f "$path1" || fail "writer did not print the record path"
base1=${path1##*/}
printf '%s\n' "$base1" |
  grep -Eq '^[0-9]{8}T[0-9]{9}Z--main--[0-9a-f]{7}--[0-9a-f]{16}\.md$' ||
  fail "record filename does not match the naming contract: $base1"
grep -F 'working_tree: "clean"' "$path1" >/dev/null || fail "clean fixture was recorded as dirty"
grep -F 'changed_files: []' "$path1" >/dev/null || fail "clean fixture lists changed files"
grep -F 'client: "claude-code"' "$path1" >/dev/null || fail "client metadata is missing"
grep -F 'session_id: "S-1"' "$path1" >/dev/null || fail "session metadata is missing"
grep -F 'task_id: "COLD-1"' "$path1" >/dev/null || fail "task metadata is missing"
grep -F 'branch: "main"' "$path1" >/dev/null || fail "branch metadata is missing"
grep -F 'schema_version: 1' "$path1" >/dev/null || fail "schema version is missing"

# 4. A later write on a dirty tree records cleanliness and changed paths.
echo 'dirty marker' >"$repo/scratch-file.txt"
sleep 1
path2=$(printf '%s' "$body" | "$helper" write --repository "$repo" --client claude-code \
  --task-id COLD-1)
test -f "$path2" || fail "second write did not publish a record"
grep -F 'working_tree: "dirty"' "$path2" >/dev/null || fail "dirty fixture was recorded as clean"
grep -F '"scratch-file.txt"' "$path2" >/dev/null || fail "changed files miss the dirty marker"
grep -F '".ai/"' "$path2" >/dev/null || fail "changed files miss the untracked .ai directory"

# 5. Resolve picks the newest tier-0 record with exact Git state.
resolved=$("$helper" resolve --repository "$repo")
printf '%s\n' "$resolved" | grep -F "Handover: $path2" >/dev/null ||
  fail "resolver did not choose the newest tier-0 record"
printf '%s\n' "$resolved" | grep -F 'Match: same_worktree_same_branch' >/dev/null ||
  fail "match class is missing"
printf '%s\n' "$resolved" | grep -F 'Git state: exact' >/dev/null || fail "exact state is missing"
printf '%s\n' "$resolved" | grep -F 'Writer and resolver run without Mix.' >/dev/null ||
  fail "authored body was not recovered"
if printf '%s\n' "$resolved" | grep -q '^Divergence:'; then
  fail "exact resolve reported divergence"
fi

path_only=$("$helper" resolve --repository "$repo" --path)
test "$path_only" = "$path2" || fail "path mode returned a different record"

# 6. A malformed candidate is skipped with a warning, never fatal.
echo 'malformed' >"$repo/.ai/handovers/bad.md"
stderr_file=$tmp_root/stderr
resolved=$("$helper" resolve --repository "$repo" 2>"$stderr_file")
printf '%s\n' "$resolved" | grep -F "Handover: $path2" >/dev/null ||
  fail "malformed candidate broke resolution"
grep -F 'handover warning: skipped' "$stderr_file" >/dev/null ||
  fail "malformed warning is missing"
grep -F 'bad.md' "$stderr_file" >/dev/null || fail "warning does not name the malformed file"
rm "$repo/.ai/handovers/bad.md"

# 6b. A schema-shaped record with a malformed created_at is rejected, not
# silently mis-sorted (created_at feeds the resolver's sort key).
sed 's/^created_at: .*/created_at: "yesterday"/' "$path2" \
  >"$repo/.ai/handovers/badtime.md"
resolved=$("$helper" resolve --repository "$repo" 2>"$stderr_file")
printf '%s\n' "$resolved" | grep -F "Handover: $path2" >/dev/null ||
  fail "malformed created_at changed the resolution winner"
grep -F 'badtime.md' "$stderr_file" >/dev/null ||
  fail "malformed created_at was not skipped with a warning"
rm "$repo/.ai/handovers/badtime.md"

# 6c. Same-second ordering: a fraction-less created_at pads to .000 in the
# sort key, so it must lose to a same-second record with .500 — and it must
# be accepted (no skip warning), not rejected.
sed 's/^created_at: .*/created_at: "2099-01-01T00:00:00.500Z"/' "$path2" \
  >"$repo/.ai/handovers/ord-a.md"
sed 's/^created_at: .*/created_at: "2099-01-01T00:00:00Z"/' "$path2" \
  >"$repo/.ai/handovers/ord-b.md"
resolved=$("$helper" resolve --repository "$repo" 2>"$stderr_file")
printf '%s\n' "$resolved" | grep -F 'Handover: ' | grep -F 'ord-a.md' >/dev/null ||
  fail "same-second fractional record did not win the sort"
if grep -F 'ord-b.md' "$stderr_file" >/dev/null; then
  fail "fraction-less created_at was rejected instead of padded"
fi
rm "$repo/.ai/handovers/ord-a.md" "$repo/.ai/handovers/ord-b.md"

# 7. After a new commit the record head is an ancestor: state advanced.
git -C "$repo" add scratch-file.txt
git -C "$repo" commit -q -m "test: advance HEAD"
resolved=$("$helper" resolve --repository "$repo")
printf '%s\n' "$resolved" | grep -F 'Git state: advanced' >/dev/null ||
  fail "advanced state is missing"
printf '%s\n' "$resolved" | grep -F 'Divergence: Current HEAD advanced beyond the handover HEAD.' \
  >/dev/null || fail "advanced divergence message is missing"

# 8. A task filter with no matching record reports normal absence.
no_match=$("$helper" resolve --repository "$repo" --task-id MISSING)
test "$no_match" = 'No relevant handover found.' || fail "absence contract changed"

# 9. A branch containing "/" is sanitized in the filename only.
git -C "$repo" checkout -q -b feature/slash-test
path3=$(printf '%s' "$body" | "$helper" write --repository "$repo" --client claude-code \
  --task-id SLASH-1)
case ${path3##*/} in
  *--feature-slash-test--*) ;;
  *) fail "slash branch was not sanitized in the filename" ;;
esac
grep -F 'branch: "feature/slash-test"' "$path3" >/dev/null ||
  fail "branch metadata lost the slash"

# 10. A second worktree of the same repository matches by branch and is
# classified different_context (records become visible after a commit).
git -C "$repo" add .ai
git -C "$repo" commit -q -m "test: track handover records"
git -C "$repo" checkout -q main
wt2=$tmp_root/second-worktree
git -C "$repo" worktree add -q "$wt2" feature/slash-test
resolved=$("$helper" resolve --repository "$wt2" --task-id SLASH-1)
printf '%s\n' "$resolved" | grep -F 'Match: same_branch' >/dev/null ||
  fail "second worktree did not match by branch"
printf '%s\n' "$resolved" | grep -F 'Git state: different_context' >/dev/null ||
  fail "second worktree state is not different_context"
printf '%s\n' "$resolved" | grep -F 'Divergence: Handover belongs to another worktree.' \
  >/dev/null || fail "worktree divergence message is missing"
printf '%s\n' "$resolved" |
  grep -F 'Divergence: Working-tree cleanliness changed since the handover.' >/dev/null ||
  fail "cleanliness divergence message is missing"

# 11. Outside a Git worktree the resolver exits 2 with the usage-class error.
plain_dir=$tmp_root/plain
mkdir -p "$plain_dir"
rc=0
if err_out=$("$helper" resolve --repository "$plain_dir" 2>&1); then
  fail "resolve outside a worktree succeeded"
else
  rc=$?
fi
[ "$rc" -eq 2 ] || fail "resolve outside a worktree exited $rc, expected 2"
printf '%s\n' "$err_out" | grep -F 'not inside a Git worktree' >/dev/null ||
  fail "worktree error message changed"

# 12. Read-only polarity check against the real repository: handover
# records must remain visible to Git (never ignored). If this fails while
# the port is landing, the sibling-owned .gitignore may not be written yet.
rc=0
if git -C "$project_root" check-ignore -q .ai/handovers/example.md; then
  rc=0
else
  rc=$?
fi
case $rc in
  0) fail ".ai/handovers is ignored in $project_root; records must stay visible to Git" ;;
  1) ;;
  *) fail "could not evaluate ignore rules in $project_root (exit $rc)" ;;
esac

echo "handover smoke tests passed"
