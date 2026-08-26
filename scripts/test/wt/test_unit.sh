#!/usr/bin/env bash
# scripts/test/wt/test_unit.sh — Pure-function unit tests for lib.sh.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
# shellcheck source=../../wt/lib.sh
source "$REPO_ROOT/scripts/wt/lib.sh"

PASS=0
FAIL=0
GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
NC=$'\033[0m'

assert_eq() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        printf '  %s✓%s %s\n' "$GREEN" "$NC" "$name"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s %s — expected=%s actual=%s\n' "$RED" "$NC" "$name" "$expected" "$actual" >&2
        FAIL=$((FAIL + 1))
    fi
}

assert_true() {
    local name="$1" rc="$2"
    if [[ "$rc" == "0" ]]; then
        printf '  %s✓%s %s\n' "$GREEN" "$NC" "$name"
        PASS=$((PASS + 1))
    else
        printf '  %s✗%s %s — got rc=%s\n' "$RED" "$NC" "$name" "$rc" >&2
        FAIL=$((FAIL + 1))
    fi
}

# ──────────────────────────────────────────────────────────────────────────
echo "── slug validation ──"
wt_is_valid_slug "foo-bar"     ; assert_true "valid: foo-bar" $?
wt_is_valid_slug "abc123"      ; assert_true "valid: abc123" $?
wt_is_valid_slug "a"           ; assert_true "valid: a (single char)" $?
! wt_is_valid_slug ""          ; assert_true "invalid: empty"  $?
! wt_is_valid_slug "Foo"       ; assert_true "invalid: uppercase" $?
! wt_is_valid_slug "-foo"      ; assert_true "invalid: leading dash" $?
! wt_is_valid_slug "foo-"      ; assert_true "invalid: trailing dash" $?
! wt_is_valid_slug "foo--bar"  ; assert_true "invalid: double dash" $?
! wt_is_valid_slug "foo_bar"   ; assert_true "invalid: underscore" $?
! wt_is_valid_slug "foo bar"   ; assert_true "invalid: space" $?
! wt_is_valid_slug "$(printf 'a%.0s' {1..65})" ; assert_true "invalid: 65 chars (too long)" $?
wt_is_valid_slug "$(printf 'a%.0s' {1..64})"   ; assert_true "valid: 64 chars (max)" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── agent validation ──"
wt_is_valid_agent "claude"     ; assert_true "valid: claude" $?
wt_is_valid_agent "human"      ; assert_true "valid: human" $?
wt_is_valid_agent "emergency"  ; assert_true "valid: emergency" $?
! wt_is_valid_agent "bob"      ; assert_true "invalid: bob" $?
! wt_is_valid_agent ""         ; assert_true "invalid: empty" $?
! wt_is_valid_agent "Claude"   ; assert_true "invalid: capitalized" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── id / branch generation ──"
id="$(wt_make_id claude api-fix 20260509-120000)"
assert_eq "id format" "claude-api-fix-20260509-120000" "$id"

branch="$(wt_make_branch claude api-fix 20260509-120000)"
assert_eq "branch format" "wt/claude/api-fix/20260509-120000" "$branch"

# ──────────────────────────────────────────────────────────────────────────
echo "── high-risk path detection ──"
wt_is_high_risk_path "mix.exs"                          ; assert_true "high-risk: mix.exs" $?
wt_is_high_risk_path "config/dev.exs"                   ; assert_true "high-risk: config/dev.exs" $?
wt_is_high_risk_path "config/runtime/foo.exs"           ; assert_true "high-risk: config/runtime/foo.exs" $?
wt_is_high_risk_path ".claude/skills/foo/bar.md"        ; assert_true "high-risk: .claude/ tree" $?
wt_is_high_risk_path "apps/prismatic_web/lib/prismatic_web/router.ex" ; assert_true "high-risk: router.ex" $?
! wt_is_high_risk_path "apps/prismatic/lib/foo.ex"      ; assert_true "not-high-risk: app code" $?
! wt_is_high_risk_path "test/foo_test.exs"              ; assert_true "not-high-risk: test file" $?

# ──────────────────────────────────────────────────────────────────────────
echo "── deterministic port hash ──"
p1="$(wt_port_phx claude-api-fix-20260509-120000)"
p2="$(wt_port_phx claude-api-fix-20260509-120000)"
assert_eq "port deterministic" "$p1" "$p2"

# ports differ for different ids
p3="$(wt_port_phx human-other-task-20260509-120000)"
if [[ "$p1" != "$p3" ]]; then
    printf '  %s✓%s ports differ for different ids: %s vs %s\n' "$GREEN" "$NC" "$p1" "$p3"
    PASS=$((PASS + 1))
else
    printf '  %s? %s ports collided (rare hash coincidence): %s == %s — non-fatal\n' "$RED" "$NC" "$p1" "$p3" >&2
    # Don't fail — collisions possible but rare. Just inform.
fi

# port in valid range
if [[ "$p1" -ge 4100 && "$p1" -lt 4900 ]]; then
    printf '  %s✓%s port in range [4100, 4900): %s\n' "$GREEN" "$NC" "$p1"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s port out of range: %s\n' "$RED" "$NC" "$p1" >&2
    FAIL=$((FAIL + 1))
fi

# ──────────────────────────────────────────────────────────────────────────
echo "── timestamp + iso8601 format ──"
ts="$(wt_timestamp)"
if [[ "$ts" =~ ^[0-9]{8}-[0-9]{6}$ ]]; then
    printf '  %s✓%s timestamp YYYYMMDD-HHMMSS: %s\n' "$GREEN" "$NC" "$ts"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s timestamp wrong: %s\n' "$RED" "$NC" "$ts" >&2
    FAIL=$((FAIL + 1))
fi

iso="$(wt_iso8601)"
if [[ "$iso" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]]; then
    printf '  %s✓%s iso8601 format: %s\n' "$GREEN" "$NC" "$iso"
    PASS=$((PASS + 1))
else
    printf '  %s✗%s iso8601 wrong: %s\n' "$RED" "$NC" "$iso" >&2
    FAIL=$((FAIL + 1))
fi

# ──────────────────────────────────────────────────────────────────────────
echo "── make_id rejects invalid input ──"
wt_make_id "bob" "valid-slug" 2>/dev/null
rc=$?
assert_eq "rejects invalid agent" "64" "$rc"

wt_make_id "claude" "INVALID" 2>/dev/null
rc=$?
assert_eq "rejects invalid slug" "64" "$rc"

# ──────────────────────────────────────────────────────────────────────────
echo "── wt_dirty_status / wt_dirty_count (ledger exclusion, P4.6) ──"
_dirty_fixture="$(mktemp -d)"
trap '[[ -n "${_dirty_fixture:-}" ]] && rm -rf "$_dirty_fixture"' EXIT
git -C "$_dirty_fixture" init -q -b main
git -C "$_dirty_fixture" config user.email "test@example.com"
git -C "$_dirty_fixture" config user.name "Test"
mkdir -p "$_dirty_fixture/.aiad/audit"
echo '{"a":1}' > "$_dirty_fixture/.aiad/audit/commit-gate-passed.jsonl"
echo "real" > "$_dirty_fixture/tracked.txt"
git -C "$_dirty_fixture" add -A
git -C "$_dirty_fixture" commit -q -m "initial"

# Clean repo: no dirt at all.
count="$(wt_dirty_count "$_dirty_fixture")"
assert_eq "clean repo: dirty_count == 0" "0" "$count"

# Only the ledger changed (simulating a gate appending a line post-commit) —
# must NOT count as dirty (this is exactly the catch-22 P4.6 fixes).
echo '{"a":2}' >> "$_dirty_fixture/.aiad/audit/commit-gate-passed.jsonl"
count="$(wt_dirty_count "$_dirty_fixture")"
assert_eq "ledger-only dirt: dirty_count == 0 (excluded)" "0" "$count"
wt_is_dirty "$_dirty_fixture" 2>/dev/null; ! [[ $? -eq 0 ]]
assert_true "ledger-only dirt: wt_is_dirty returns false (rc=1)" $?

# Real change alongside the ledger noise — must still be caught.
echo "changed" >> "$_dirty_fixture/tracked.txt"
count="$(wt_dirty_count "$_dirty_fixture")"
assert_eq "real + ledger dirt: dirty_count == 1 (ledger still excluded)" "1" "$count"
wt_is_dirty "$_dirty_fixture" 2>/dev/null
assert_true "real + ledger dirt: wt_is_dirty returns true (rc=0)" $?

rm -rf "$_dirty_fixture"
trap - EXIT

# ──────────────────────────────────────────────────────────────────────────
printf '\nunit summary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" == "0" ]]
