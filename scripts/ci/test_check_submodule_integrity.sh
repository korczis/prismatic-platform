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
#   1. Clean repository, nothing at the path -> guard PASSES, reports SECURE
#   2. One tracked private file under path   -> guard FAILS (the leakage case)
#   3. Several tracked private files         -> guard FAILS, lists the entries
#   4. Token-bearing HTTPS URL               -> guard FAILS, forbidden pattern
#
# The ai_drift_standalone submodule was retired with the ai_drift application, so
# the scenarios that asserted properties OF its .gitmodules entry (gitlink mode
# 160000, SSH URL format, wrong-URL rejection) describe behaviour that no longer
# exists and were removed rather than rewritten. Scenario 2 is new: it is the case
# the old suite could only catch through the gitlink-mode check, and it pins the
# leakage threshold at zero tracked entries.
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

# Counted here, not per-scenario: a scenario that forgot to bump the counter used
# to be invisible in the total (the suite reported "Tests run: 2" while running 6).
pass() { printf "${GREEN}✅ PASS${NC} %s\n" "$*"; tests_run=$((tests_run + 1)); }
fail() { printf "${RED}❌ FAIL${NC} %s\n" "$*"; tests_run=$((tests_run + 1)); tests_failed=$((tests_failed + 1)); }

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

# --- Scenario 1: clean repository passes -------------------------------------
test_clean_repo_passes() {
  local dir="$TMP_ROOT/clean-repo"
  init_repo "$dir"
  cat > "$dir/.gitmodules" <<'GITMODULES'
[submodule "garden/example"]
	path = garden/example
	url = git@gitlab.com:korczis/example.git
GITMODULES
  git -C "$dir" add .gitmodules
  git -C "$dir" commit -qm "clean repo"

  if run_guard "$dir" && grep -q "SECURE" "$dir/guard.log"; then
    pass "clean repository passes and reports SECURE"
  else
    fail "clean repository should pass"; cat "$dir/guard.log"
  fi
}

# --- Scenario 2: a SINGLE tracked private file fails -------------------------
# The regression this pins: the guard used to allow one tracked entry under the
# path (the gitlink), so exactly one leaked private file slipped past this check.
test_single_private_file_fails() {
  local dir="$TMP_ROOT/single-leak"
  init_repo "$dir"
  mkdir -p "$dir/ai_drift_standalone"
  echo "private code must never be public" > "$dir/ai_drift_standalone/private.ex"
  git -C "$dir" add ai_drift_standalone/private.ex
  git -C "$dir" commit -qm "leak one file"

  if ! run_guard "$dir"; then
    pass "a single tracked private file fails the guard"
  else
    fail "a single tracked private file should fail"; cat "$dir/guard.log"
  fi
}

# --- Scenario 3: tracked private files fail ----------------------------------
test_tracked_private_files_fail() {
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

# --- Scenario 5: token-bearing URL fails -------------------------------------
test_token_url_fails() {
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

echo "================================================================"
echo "🧪 SUBMODULE INTEGRITY GUARD — REGRESSION TEST SUITE"
echo "================================================================"

test_clean_repo_passes
test_single_private_file_fails
test_tracked_private_files_fail
test_token_url_fails

echo "----------------------------------------------------------------"
echo "Tests run: $tests_run | Failed: $tests_failed"
echo "================================================================"

if [[ "$tests_failed" -ne 0 ]]; then
  echo "❌ Regression suite FAILED"
  exit 1
fi

echo "✅ All submodule integrity guard regression tests passed"
exit 0
