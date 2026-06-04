#!/usr/bin/env bash
# scripts/test/wt/test_integration.sh — End-to-end tests in isolated git repo.
set -uo pipefail

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
NC=$'\033[0m'
PASS=0
FAIL=0

# Resolve repo root + wt CLI BEFORE chdir.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_REPO="$(cd "$SCRIPT_DIR/../../.." && pwd)"
WT_CLI="$ORIG_REPO/scripts/wt/wt"

assert_pass() {
    local name="$1" rc="$2"
    if [[ "$rc" == "0" ]]; then
        printf '  %s✓%s %s\n' "$GREEN" "$NC" "$name"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s %s (rc=%s)\n' "$RED" "$NC" "$name" "$rc" >&2
        FAIL=$((FAIL + 1))
    fi
}

assert_fail() {
    local name="$1" rc="$2"
    if [[ "$rc" != "0" ]]; then
        printf '  %s✓%s %s (correctly failed, rc=%s)\n' "$GREEN" "$NC" "$name" "$rc"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s %s (expected fail but got rc=0)\n' "$RED" "$NC" "$name" >&2
        FAIL=$((FAIL + 1))
    fi
}

assert_grep() {
    local name="$1" pattern="$2" file="$3"
    if grep -q "$pattern" "$file" 2>/dev/null; then
        printf '  %s✓%s %s\n' "$GREEN" "$NC" "$name"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s %s (pattern not found: %s in %s)\n' "$RED" "$NC" "$name" "$pattern" "$file" >&2
        FAIL=$((FAIL + 1))
    fi
}

# ──────────────────────────────────────────────────────────────────────────
# Set up isolated test repo
# ──────────────────────────────────────────────────────────────────────────
TMPDIR_ROOT="$(mktemp -d -t prismatic-wt-test-XXXXXX)"
TMP_REPO="$TMPDIR_ROOT/repo"
TMP_WT_PARENT="$TMPDIR_ROOT/worktrees"
trap 'rm -rf "$TMPDIR_ROOT"' EXIT

git init -q -b main "$TMP_REPO"
# shellcheck disable=SC2164
cd "$TMP_REPO"
git config user.email "test@example.com"
git config user.name "Test"

# Mirror wt scripts into test repo so paths resolve.
mkdir -p "$TMP_REPO/scripts/wt"
cp "$ORIG_REPO/scripts/wt/lib.sh"        "$TMP_REPO/scripts/wt/lib.sh"
cp "$ORIG_REPO/scripts/wt/operations.sh" "$TMP_REPO/scripts/wt/operations.sh"
cp "$ORIG_REPO/scripts/wt/wt"            "$TMP_REPO/scripts/wt/wt"
chmod +x "$TMP_REPO/scripts/wt/wt"

echo "# test repo" > README.md
git add README.md
git commit -q -m "initial"

export WT_PARENT_ROOT="$TMP_WT_PARENT"
export WT_ASSUME_YES=1

WT="$TMP_REPO/scripts/wt/wt"

# ──────────────────────────────────────────────────────────────────────────
echo "── help output ──"
"$WT" help >/dev/null 2>&1 ; assert_pass "wt help" $?
"$WT" new --help >/dev/null 2>&1 ; assert_pass "wt new --help" $?
"$WT" doctor --help >/dev/null 2>&1 ; assert_pass "wt doctor --help" $?
"$WT" merge --help >/dev/null 2>&1 ; assert_pass "wt merge --help" $?

# Unknown subcommand fails.
"$WT" unknown-cmd >/dev/null 2>&1 ; assert_fail "wt unknown-cmd" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── wt new: success ──"
"$WT" new claude testing-foo main >/dev/null 2>&1 ; assert_pass "create wt: claude/testing-foo" $?

# Verify metadata exists.
metadata_count="$(ls -1 "$TMP_REPO/.claude/worktrees/active/"*.json 2>/dev/null | wc -l | tr -d ' ')"
if [[ "$metadata_count" == "1" ]]; then
    printf '  %s✓%s metadata file created\n' "$GREEN" "$NC"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s expected 1 metadata, got %s\n' "$RED" "$NC" "$metadata_count" >&2
    FAIL=$((FAIL + 1))
fi

WT_META="$(ls -1 "$TMP_REPO/.claude/worktrees/active/"*.json | head -1)"
WT_ID="$(jq -r '.id' "$WT_META")"
WT_PATH="$(jq -r '.path' "$WT_META")"
WT_BRANCH="$(jq -r '.branch' "$WT_META")"

assert_grep "metadata id format" "^claude-testing-foo-" <(echo "$WT_ID")
assert_grep "metadata branch format" "^wt/claude/testing-foo/" <(echo "$WT_BRANCH")

# Worktree directory exists.
# shellcheck disable=SC2319
[[ -d "$WT_PATH" ]] ; assert_pass "worktree dir exists" $?

# Branch exists.
git -C "$WT_PATH" rev-parse --verify HEAD >/dev/null 2>&1 ; assert_pass "worktree branch checked out" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── wt new: validation rejection ──"
"$WT" new bob valid-slug main >/dev/null 2>&1 ; assert_fail "reject invalid agent" $?
"$WT" new claude UPPERCASE main >/dev/null 2>&1 ; assert_fail "reject invalid slug" $?
"$WT" new claude valid-slug nonexistent-base >/dev/null 2>&1 ; assert_fail "reject nonexistent base" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── wt list ──"
"$WT" list >/dev/null 2>&1 ; assert_pass "wt list" $?
"$WT" list --json >/tmp/wt-list-json.txt 2>/dev/null
if jq -e '.[0].id' /tmp/wt-list-json.txt >/dev/null 2>&1; then
    printf '  %s✓%s wt list --json valid JSON\n' "$GREEN" "$NC"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s wt list --json invalid\n' "$RED" "$NC" >&2
    FAIL=$((FAIL + 1))
fi

# ──────────────────────────────────────────────────────────────────────────
echo "── wt current ──"
output="$( cd "$TMP_REPO" && "$WT" current 2>/dev/null )"
assert_grep "wt current returns ROOT in main" "ROOT" <(echo "$output")

output="$( cd "$WT_PATH" && "$WT" current 2>/dev/null )"
assert_grep "wt current returns id in worktree" "$WT_ID" <(echo "$output")

# ──────────────────────────────────────────────────────────────────────────
echo "── wt env ──"
output="$( cd "$WT_PATH" && "$WT" env 2>/dev/null )"
assert_grep "env: PRISMATIC_WORKTREE_ID" "PRISMATIC_WORKTREE_ID=$WT_ID" <(echo "$output")
assert_grep "env: MIX_BUILD_PATH"        "MIX_BUILD_PATH="              <(echo "$output")
assert_grep "env: PHX_PORT"              "PHX_PORT="                    <(echo "$output")
assert_grep "env: TEST_DB_SUFFIX"        "PRISMATIC_TEST_DB_SUFFIX="    <(echo "$output")

output="$( cd "$WT_PATH" && "$WT" env --export 2>/dev/null )"
assert_grep "env --export prefix" "^export PHX_PORT=" <(echo "$output")

# ──────────────────────────────────────────────────────────────────────────
echo "── wt claim / unclaim ──"
( cd "$WT_PATH" && "$WT" claim "apps/some_app/lib/" "scripts/foo.sh" >/dev/null 2>&1 )
assert_pass "wt claim 2 paths" $?

claimed_count="$(jq -r '.claimed_paths | length' "$WT_META")"
if [[ "$claimed_count" == "2" ]]; then
    printf '  %s✓%s metadata has 2 claimed paths\n' "$GREEN" "$NC"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s expected 2 claims, got %s\n' "$RED" "$NC" "$claimed_count" >&2
    FAIL=$((FAIL + 1))
fi

# Idempotent claim (no duplicates).
( cd "$WT_PATH" && "$WT" claim "apps/some_app/lib/" >/dev/null 2>&1 )
claimed_count="$(jq -r '.claimed_paths | length' "$WT_META")"
assert_grep "claim is idempotent (still 2)" "^2$" <(echo "$claimed_count")

# Unclaim.
( cd "$WT_PATH" && "$WT" unclaim "scripts/foo.sh" >/dev/null 2>&1 )
claimed_count="$(jq -r '.claimed_paths | length' "$WT_META")"
assert_grep "unclaim removes (now 1)" "^1$" <(echo "$claimed_count")

# ──────────────────────────────────────────────────────────────────────────
echo "── claim overlap detection ──"
# Create a 2nd worktree, try to claim same path → should fail without --allow-overlap.
"$WT" new human other-task main >/dev/null 2>&1
# shellcheck disable=SC2010
WT2_META="$(ls -1 "$TMP_REPO/.claude/worktrees/active/"*.json | grep human || true)"
WT2_PATH="$(jq -r '.path' "$WT2_META")"
WT2_ID="$(jq -r '.id' "$WT2_META")"

# Claim same path that worktree 1 has → should refuse.
( cd "$WT2_PATH" && "$WT" claim "apps/some_app/lib/" >/dev/null 2>&1 )
assert_fail "claim refuses overlap (without --allow-overlap)" $?

# With --allow-overlap → succeeds (because not high-risk).
( cd "$WT2_PATH" && "$WT" claim --allow-overlap "apps/some_app/lib/" >/dev/null 2>&1 )
assert_pass "claim succeeds with --allow-overlap (non-high-risk)" $?

# High-risk overlap → MUST fail even with --allow-overlap.
( cd "$WT_PATH" && "$WT" claim "mix.exs" >/dev/null 2>&1 )
( cd "$WT2_PATH" && "$WT" claim --allow-overlap "mix.exs" >/dev/null 2>&1 )
assert_fail "claim refuses high-risk path overlap (even with --allow-overlap)" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── wt doctor ──"
"$WT" doctor >/dev/null 2>&1
rc=$?
# Will report warnings (overlap on apps/some_app/lib/) but not error (non-high-risk).
if [[ "$rc" == "1" || "$rc" == "0" ]]; then
    printf '  %s✓%s doctor: warning-level (rc=%s)\n' "$GREEN" "$NC" "$rc"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s doctor unexpected rc=%s\n' "$RED" "$NC" "$rc" >&2
    FAIL=$((FAIL + 1))
fi

# ──────────────────────────────────────────────────────────────────────────
echo "── event log ──"
EVENTS_LOG="$TMP_REPO/.claude/worktrees/events.jsonl"
# shellcheck disable=SC2319
[[ -f "$EVENTS_LOG" ]] ; assert_pass "events.jsonl exists" $?

event_count="$(wc -l < "$EVENTS_LOG" | tr -d ' ')"
if [[ "$event_count" -ge 4 ]]; then
    printf '  %s✓%s events log has %d entries\n' "$GREEN" "$NC" "$event_count"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s events log has only %d entries (expected ≥4)\n' "$RED" "$NC" "$event_count" >&2
    FAIL=$((FAIL + 1))
fi

# Each event must be valid JSON.
all_valid=1
while IFS= read -r line; do
    if ! echo "$line" | jq -e . >/dev/null 2>&1; then
        all_valid=0
        break
    fi
done < "$EVENTS_LOG"
# shellcheck disable=SC2319
[[ "$all_valid" == "1" ]] ; assert_pass "all event log entries are valid JSON" $?

# Required fields in events.
first_event="$(head -1 "$EVENTS_LOG")"
for field in timestamp event worktree_id branch actor command result details; do
    if echo "$first_event" | jq -e ".$field" >/dev/null 2>&1; then
        printf '  %s✓%s event has field: %s\n' "$GREEN" "$NC" "$field"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s event missing field: %s\n' "$RED" "$NC" "$field" >&2
        FAIL=$((FAIL + 1))
    fi
done

# ──────────────────────────────────────────────────────────────────────────
echo "── wt status ──"
( cd "$WT_PATH" && "$WT" status >/dev/null 2>&1 ) ; assert_pass "wt status (in worktree)" $?
"$WT" status "$WT_ID" >/dev/null 2>&1 ; assert_pass "wt status with explicit id" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── wt clean dirty protection ──"
# Create a dirty worktree (uncommitted change).
echo "dirty" > "$WT_PATH/dirty.txt"
# Mark as abandoned so it becomes a candidate.
"$WT" abandon "$WT_ID" --force >/dev/null 2>&1
# Try to clean: should refuse (dirty).
WT_ASSUME_YES=1 "$WT" clean --force >/tmp/wt-clean-out.txt 2>&1 || true
if grep -q "DIRTY" /tmp/wt-clean-out.txt; then
    printf '  %s✓%s clean refuses dirty worktree\n' "$GREEN" "$NC"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s clean did not detect dirty\n' "$RED" "$NC" >&2
    cat /tmp/wt-clean-out.txt >&2
    FAIL=$((FAIL + 1))
fi
# shellcheck disable=SC2319
[[ -d "$WT_PATH" ]] ; assert_pass "dirty worktree preserved on disk" $?

# Clean up: remove dirty file then clean.
rm -f "$WT_PATH/dirty.txt"

# ──────────────────────────────────────────────────────────────────────────
echo "── wt clean --dry-run ──"
"$WT" clean --dry-run >/tmp/wt-clean-dry.txt 2>&1 || true
assert_grep "dry-run shows abandoned candidate" "abandoned" /tmp/wt-clean-dry.txt

# ──────────────────────────────────────────────────────────────────────────
echo "── wt repair-metadata --dry-run ──"
# Delete one metadata file, run repair.
rm -f "$WT_META"
"$WT" repair-metadata --dry-run >/tmp/wt-repair.txt 2>&1
assert_grep "repair finds missing metadata (dry-run)" "would create" /tmp/wt-repair.txt

# Run repair for real.
"$WT" repair-metadata >/dev/null 2>&1
# shellcheck disable=SC2319
[[ -f "$WT_META" ]] ; assert_pass "metadata recreated" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── metadata schema ──"
required_keys=(schema_version id path branch base_branch base_commit created_at updated_at owner_agent purpose status claimed_paths blocked_paths merge_target quality_status last_known_head notes emergency_override)
for key in "${required_keys[@]}"; do
    if jq -e --arg k "$key" 'has($k)' "$WT_META" >/dev/null; then
        printf '  %s✓%s metadata has key: %s\n' "$GREEN" "$NC" "$key"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s metadata missing key: %s\n' "$RED" "$NC" "$key" >&2
        FAIL=$((FAIL + 1))
    fi
done

# ──────────────────────────────────────────────────────────────────────────
echo "── archive flow ──"
"$WT" abandon "$WT_ID" --force >/dev/null 2>&1
status="$(jq -r '.status' "$WT_META")"
assert_grep "abandoned status set" "abandoned" <(echo "$status")

# Force-clean to archive (run from test repo, not host repo).
( cd "$TMP_REPO" && WT_ASSUME_YES=1 "$WT" clean --force >/dev/null 2>&1 ) || true
WT_ARCHIVE="$TMP_REPO/.claude/worktrees/archive/$WT_ID.json"
[[ -f "$WT_ARCHIVE" ]] ; assert_pass "metadata archived after clean" $?
[[ ! -f "$WT_META" ]] ; assert_pass "active metadata removed after archive" $?

# ──────────────────────────────────────────────────────────────────────────
printf '\nintegration summary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" == "0" ]]
