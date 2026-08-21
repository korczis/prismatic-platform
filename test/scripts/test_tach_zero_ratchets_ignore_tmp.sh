#!/usr/bin/env bash
# Regression test: scripts/validate-tach-missing-tests.sh and
# scripts/validate-zero-bare-rescue.sh must not count files under a
# gitignored apps/<app>/tmp/ directory.
#
# Bug: both scripts walked `find apps -path "*/lib/*"` with no `tmp/`
# exclusion. ExUnit `@tag :tmp_dir` fixtures that build throwaway
# `lib/x.ex` trees (apps/prismatic_dev's bench/seed tests do exactly
# this to exercise compile/relocate machinery) matched that pattern and
# were counted as real, permanent, untested production modules — and as
# real bare-rescue violations, since validate-zero-bare-rescue.sh also
# scans `.exs`. A commit gate run that catches the tree between a
# `mix test` run and its own cleanup saw a false ratchet regression
# proportional to whatever fixture files were on disk at that instant.
#
# This test proves the fix by planting exactly that shape of fixture
# (a bare-rescue lib/*.ex with no test file, under apps/<real-app>/tmp/)
# and asserting both scripts' current counts are unaffected by its
# presence — mutation-proven by re-running with the `tmp/` exclusion
# reverted, which must then show the fixture counted.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$REPO_ROOT" || exit 2

TACH_SCRIPT="$REPO_ROOT/scripts/validate-tach-missing-tests.sh"
ZERO_SCRIPT="$REPO_ROOT/scripts/validate-zero-bare-rescue.sh"

for f in "$TACH_SCRIPT" "$ZERO_SCRIPT"; do
  [[ -x "$f" ]] || { printf 'FATAL: subject not found or not executable: %s\n' "$f"; exit 2; }
done

# A real, tracked app under apps/ to plant a tmp/ fixture inside — pick the
# smallest one that already exists so we do not need to invent a fake app
# directory (find requires apps/<app>/lib to be a real path component).
FIXTURE_APP="apps/prismatic_core"
[[ -d "$FIXTURE_APP/lib" ]] || { printf 'FATAL: expected fixture host %s/lib to exist\n' "$FIXTURE_APP"; exit 2; }

FIXTURE_DIR="$FIXTURE_APP/tmp/tach_zero_ratchet_regression_test"
cleanup() { rm -rf "$FIXTURE_DIR"; }
trap cleanup EXIT

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf '  \xE2\x9C\x93 %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  \xE2\x9C\x97 %s\n' "$1"; }

plant_fixture() {
  rm -rf "$FIXTURE_DIR"
  mkdir -p "$FIXTURE_DIR/lib"
  # No matching test/<rel>_test.exs anywhere — a real TACH miss if counted.
  # A bare rescue with no exception type — a real ZERO violation if counted.
  cat > "$FIXTURE_DIR/lib/tach_zero_fixture.ex" <<'EOF'
defmodule TachZeroFixture do
  def risky do
    1 / 0
  rescue
    _ -> :error
  end
end
EOF
}

printf '\n== TACH missing-test ratchet ignores apps/*/tmp/ ==\n'
BASE_TACH="$("$TACH_SCRIPT" check 2>&1)"
BASE_TACH_CURRENT="$(printf '%s' "$BASE_TACH" | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"

plant_fixture
WITH_FIXTURE_TACH="$("$TACH_SCRIPT" check 2>&1)"
WITH_FIXTURE_TACH_CURRENT="$(printf '%s' "$WITH_FIXTURE_TACH" | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"

if [[ "$BASE_TACH_CURRENT" == "$WITH_FIXTURE_TACH_CURRENT" ]]; then
  pass "TACH count unchanged with a tmp/ fixture present ($BASE_TACH_CURRENT)"
else
  fail "TACH count changed: $BASE_TACH_CURRENT -> $WITH_FIXTURE_TACH_CURRENT (tmp/ fixture was counted)"
fi

printf '   MUTATION (tmp/ exclusion removed from validate-tach-missing-tests.sh):\n'
MUT_TACH="$(mktemp)"
sed -e 's|^\( *\)-not -path "apps/\*/tmp/\*" \\$|\1|' "$TACH_SCRIPT" > "$MUT_TACH"
chmod +x "$MUT_TACH"
if grep -q -- '-not -path "apps/\*/tmp/\*"' "$MUT_TACH"; then
  fail "mutation surgery did not remove the tmp/ exclusion — assertion proves nothing"
else
  MUT_CURRENT="$(cd "$REPO_ROOT" && "$MUT_TACH" check 2>&1 | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"
  if [[ "$MUT_CURRENT" != "$WITH_FIXTURE_TACH_CURRENT" ]]; then
    pass "mutant (no tmp/ exclusion) counts the fixture differently ($BASE_TACH_CURRENT -> $MUT_CURRENT) — assertion is load-bearing"
  else
    fail "mutant still ignored the fixture; assertion 1 would not have caught the original bug"
  fi
fi
rm -f "$MUT_TACH"

printf '\n== ZERO bare-rescue ratchet ignores apps/*/tmp/ ==\n'
plant_fixture
BASE_ZERO="$("$ZERO_SCRIPT" check 2>&1)"
BASE_ZERO_CURRENT="$(printf '%s' "$BASE_ZERO" | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"
cleanup
NO_FIXTURE_ZERO="$("$ZERO_SCRIPT" check 2>&1)"
NO_FIXTURE_ZERO_CURRENT="$(printf '%s' "$NO_FIXTURE_ZERO" | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"

if [[ "$BASE_ZERO_CURRENT" == "$NO_FIXTURE_ZERO_CURRENT" ]]; then
  pass "bare-rescue count unchanged with a tmp/ fixture present ($NO_FIXTURE_ZERO_CURRENT)"
else
  fail "bare-rescue count changed: $NO_FIXTURE_ZERO_CURRENT -> $BASE_ZERO_CURRENT (tmp/ fixture was counted)"
fi

printf '   MUTATION (tmp/ exclusion removed from validate-zero-bare-rescue.sh):\n'
plant_fixture
MUT_ZERO="$(mktemp)"
sed -e 's|^\( *\)-not -path "apps/\*/tmp/\*" 2>/dev/null \\$|\12>/dev/null \\|' "$ZERO_SCRIPT" > "$MUT_ZERO"
chmod +x "$MUT_ZERO"
if grep -q -- '-not -path "apps/\*/tmp/\*"' "$MUT_ZERO"; then
  fail "mutation surgery did not remove the tmp/ exclusion — assertion proves nothing"
else
  MUT_ZERO_CURRENT="$(cd "$REPO_ROOT" && "$MUT_ZERO" check 2>&1 | grep -oE 'Current:[[:space:]]*[0-9]+' | grep -oE '[0-9]+')"
  if [[ "$MUT_ZERO_CURRENT" != "$NO_FIXTURE_ZERO_CURRENT" ]]; then
    pass "mutant (no tmp/ exclusion) counts the fixture differently ($NO_FIXTURE_ZERO_CURRENT -> $MUT_ZERO_CURRENT) — assertion is load-bearing"
  else
    fail "mutant still ignored the fixture; assertion 2 would not have caught the original bug"
  fi
fi
rm -f "$MUT_ZERO"
cleanup

echo ""
echo "  $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]]
