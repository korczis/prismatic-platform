#!/bin/sh
# Smoke tests for scripts/prompt-log (.ai/ prompt-provenance writer).
# Everything runs inside a throwaway temp directory except two read-only
# check-ignore assertions against this repository's .gitignore polarity.
set -eu

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

# shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck disable=SC1007 # CDPATH= is a deliberate empty assignment scoped to cd
project_root=$(CDPATH= cd -- "$script_dir/.." && pwd)
helper=$script_dir/prompt-log
tmp_root=$(mktemp -d "${TMPDIR:-/tmp}/prismatic ai-protocol.XXXXXX")
trap 'rm -rf "$tmp_root"' EXIT HUP INT TERM

fail() {
  echo "test-prompt-log: $*" >&2
  exit 1
}

repo=$tmp_root/repository
mkdir -p "$repo"
git -C "$repo" init -q
git -C "$repo" config user.name "Prompt Log Test"
git -C "$repo" config user.email "prompt-log@example.invalid"
git -C "$repo" commit -q --allow-empty -m "test: initialize fixture"

# shellcheck disable=SC2016 # the fixture must carry literal $HOME/$(whoami)/backticks
prompt='Unicode: žluťoučký kůň

```sh
echo "$HOME"; $(whoami) && `hostname` && *
```'

output=$(printf '%s' "$prompt" |
  "$helper" --repository "$repo" --client manual --session-id session-1)
path=$(printf '%s\n' "$output" | tail -n 1)
test "$output" = "$path" || fail "CLI printed more than the record path"
test -f "$path" || fail "CLI did not report a stored entry"

base=$(basename "$path")
printf '%s\n' "$base" | grep -Eq '^[0-9]{8}T[0-9]{9}Z--[0-9a-f]{16}\.md$' ||
  fail "record filename does not match the timestamp--suffix pattern: $base"

stored=$(awk '/^---$/ { d++; next } d >= 2 { print }' "$path")
test "$stored" = "$prompt" || fail "stored body is not byte-exact"

grep -F 'schema_version: 1' "$path" >/dev/null || fail "schema_version metadata is missing"
grep -F 'client: "manual"' "$path" >/dev/null || fail "client metadata is missing"
grep -F 'session_id: "session-1"' "$path" >/dev/null || fail "session metadata is missing"
head_sha=$(git -C "$repo" rev-parse HEAD)
grep -F "head: \"$head_sha\"" "$path" >/dev/null || fail "head metadata is missing or wrong"

# Default client is "manual" when --client is omitted; a second write must
# never overwrite the first record.
second=$(printf '%s' "$prompt" | "$helper" --repository "$repo")
test -f "$second" || fail "second write did not report a stored entry"
test "$second" != "$path" || fail "second write reused the first record path"
grep -F 'client: "manual"' "$second" >/dev/null || fail "default client metadata is missing"
grep -F 'session_id: null' "$second" >/dev/null || fail "absent session must encode as null"
count=$(find "$repo/.ai/history/prompts" -type f -name '*.md' | wc -l | tr -d ' ')
test "$count" = 2 || fail "expected exactly two records, found $count"

status=0
printf '' | "$helper" --repository "$repo" \
  >"$tmp_root/out" 2>"$tmp_root/err" || status=$?
test "$status" = 1 || fail "empty prompt must exit 1, got $status"
test ! -s "$tmp_root/out" || fail "empty prompt wrote to stdout"
grep -F "prompt input is empty" "$tmp_root/err" >/dev/null ||
  fail "empty prompt diagnostic is missing"

non_git=$tmp_root/not-a-repository
mkdir -p "$non_git"
status=0
(cd "$non_git" && printf 'prompt' | "$helper") \
  >"$tmp_root/out" 2>"$tmp_root/err" || status=$?
test "$status" = 2 || fail "non-Git invocation must exit 2, got $status"
grep -F "not inside a Git worktree" "$tmp_root/err" >/dev/null ||
  fail "non-Git diagnostic is missing"

# Read-only polarity assertions against the real repository: raw records are
# gitignored, the README stays visible. The ignore entries are provisioned
# separately; a failure here means .gitignore is not wired yet.
git -C "$project_root" check-ignore -q .ai/history/prompts/example.md ||
  fail "raw prompt history is not gitignored in $project_root"
if git -C "$project_root" check-ignore -q .ai/history/prompts/README.md; then
  fail "prompt-history README must remain visible to Git"
fi

echo "prompt-log smoke tests passed"
