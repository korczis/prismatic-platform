#!/usr/bin/env bash
#
# Regression test suite for scripts/ci/check_submodule_integrity.sh
#
# Each scenario builds an isolated throwaway git repository in $TMPDIR, copies
# the guard under test into it, and asserts the guard's pass/fail behaviour and
# diagnostic output. No network access and no access to the private AI Drift
# repository are required — gitlinks are synthesised locally via
# `git update-index --cacheinfo`.
#
# Covered scenarios:
#   1. Valid gitlink (mode 160000)          -> guard PASSES, reports SECURE
#   2. Missing gitlink (only .gitmodules)   -> guard FAILS
#   3. Tracked private files under path     -> guard FAILS, mentions tracked
#   4. SSH .gitmodules URL                   -> guard PASSES the URL checks
#   5. Token-bearing HTTPS URL               -> guard FAILS, forbidden pattern
#   6. Wrong submodule URL                   -> guard FAILS the URL format check
#
# Exit code: 0 if every scenario behaves as expected, 1 otherwise.

set -euo pipefail

GUARD_UNDER_TEST="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/check_submodule_integrity.sh"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

tests_run=0
tests_failed=0

pass() { printf "${GREEN}✅ PASS${NC} %s\n" "$*"; }
fail() { printf "${RED}❌ FAIL${NC} %s\n" "$*"; tests_failed=$((tests_failed + 1)); }

# A real submodule commit SHA cannot be fetched offline, so synthesise a
# deterministic 40-hex placeholder. The guard only inspects the tree MODE
# (160000), never resolves the target object, so any well-formed SHA works.
FAKE_SHA="a9e5af85a66ac09da70b5a79f730c9cc4146720c"

init_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" config user.email "test@example.invalid"
  git -C "$dir" config user.name "CI Test"
  git -C "$dir" config commit.gpgsign false
  echo "# fixture" > "$dir/README.md"
  git -C "$dir" add README.md
  git -C "$dir" commit -q -m "init"
}

write_gitmodules() {
  local dir="$1" url="$2"
  cat > "$dir/.gitmodules" <<EOF
[submodule "ai_drift_standalone"]
	path = ai_drift_standalone
	url = $url
EOF
}

# Run the guard inside a repo dir; capture combined output + exit code.
run_guard() {
  local dir="$1"
  ( cd "$dir" && bash "$GUARD_UNDER_TEST" ) > "$dir/guard.log" 2>&1
}

# --- Scenario 1: valid gitlink passes ----------------------------------------
test_valid_gitlink_passes() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/valid"
  init_repo "$dir"
  write_gitmodules "$dir" "git@gitlab.com:nguyen43/ai-drift.git"
  git -C "$dir" update-index --add --cacheinfo 160000 "$FAKE_SHA" ai_drift_standalone
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -q -m "add gitlink"

  if run_guard "$dir" && grep -q "SECURE" "$dir/guard.log"; then
    pass "valid gitlink passes and reports SECURE"
  else
    fail "valid gitlink should pass"; cat "$dir/guard.log"
  fi
}

# --- Scenario 2: missing gitlink fails ---------------------------------------
test_missing_gitlink_fails() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/missing"
  init_repo "$dir"
  write_gitmodules "$dir" "git@gitlab.com:nguyen43/ai-drift.git"
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -q -m "gitmodules only, no gitlink"

  if ! run_guard "$dir" && grep -q "ai_drift_standalone" "$dir/guard.log"; then
    pass "missing gitlink fails and names ai_drift_standalone"
  else
    fail "missing gitlink should fail"; cat "$dir/guard.log"
  fi
}

# --- Scenario 3: tracked private files fail ----------------------------------
test_tracked_private_files_fail() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/tracked"
  init_repo "$dir"
  write_gitmodules "$dir" "git@gitlab.com:nguyen43/ai-drift.git"
  mkdir -p "$dir/ai_drift_standalone"
  echo "private code must never be public" > "$dir/ai_drift_standalone/private.ex"
  git -C "$dir" add .gitmodules ai_drift_standalone/private.ex
  git -C "$dir" commit -q -m "bad: tracked private files"

  if ! run_guard "$dir"; then
    pass "tracked private files fail the guard"
  else
    fail "tracked private files should fail"; cat "$dir/guard.log"
  fi
}

# --- Scenario 4: SSH URL passes URL checks -----------------------------------
test_ssh_url_passes() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/ssh"
  init_repo "$dir"
  write_gitmodules "$dir" "git@gitlab.com:nguyen43/ai-drift.git"
  git -C "$dir" update-index --add --cacheinfo 160000 "$FAKE_SHA" ai_drift_standalone
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -q -m "ssh url + gitlink"

  if run_guard "$dir" && grep -q "uses SSH URL" "$dir/guard.log"; then
    pass "SSH URL passes the URL checks"
  else
    fail "SSH URL should pass"; cat "$dir/guard.log"
  fi
}

# --- Scenario 5: token-bearing URL fails -------------------------------------
test_token_url_fails() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/token"
  init_repo "$dir"
  write_gitmodules "$dir" "https://oauth2:glpat-EXAMPLE@gitlab.com/nguyen43/ai-drift.git"
  git -C "$dir" update-index --add --cacheinfo 160000 "$FAKE_SHA" ai_drift_standalone
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -q -m "token-bearing url"

  if ! run_guard "$dir" && grep -q "forbidden pattern" "$dir/guard.log"; then
    pass "token-bearing URL fails with forbidden-pattern diagnostic"
  else
    fail "token-bearing URL should fail"; cat "$dir/guard.log"
  fi
}

# --- Scenario 6: wrong URL fails URL-format check ----------------------------
test_wrong_url_fails() {
  tests_run=$((tests_run + 1))
  local dir="$TMP_ROOT/wrongurl"
  init_repo "$dir"
  write_gitmodules "$dir" "git@github.com:someone/wrong-repo.git"
  git -C "$dir" update-index --add --cacheinfo 160000 "$FAKE_SHA" ai_drift_standalone
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -q -m "wrong url"

  if ! run_guard "$dir"; then
    pass "wrong submodule URL fails the URL-format check"
  else
    fail "wrong submodule URL should fail"; cat "$dir/guard.log"
  fi
}

echo "================================================================"
echo "🧪 SUBMODULE INTEGRITY GUARD — REGRESSION TEST SUITE"
echo "================================================================"

test_valid_gitlink_passes
test_missing_gitlink_fails
test_tracked_private_files_fail
test_ssh_url_passes
test_token_url_fails
test_wrong_url_fails

echo "----------------------------------------------------------------"
echo "Tests run: $tests_run | Failed: $tests_failed"
echo "================================================================"

if [[ "$tests_failed" -ne 0 ]]; then
  echo "❌ Regression suite FAILED"
  exit 1
fi

echo "✅ All submodule integrity guard regression tests passed"
exit 0
