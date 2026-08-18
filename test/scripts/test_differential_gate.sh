#!/usr/bin/env bash
# Locks the differential merge-result comparison (#1930):
#   - failures already in baseline are tolerated (no output)
#   - a NEW failure is reported
#   - missing baseline = absolute mode (everything reported)
#   - baseline comments/blank lines are ignored
#   - baseline lines and quality-full fail() literals stay in sync
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
# shellcheck source=scripts/ci/lib-differential.sh
. "$REPO_ROOT/scripts/ci/lib-differential.sh"

PASS=0
FAIL=0
ok()   { echo "  OK   $*"; PASS=$((PASS + 1)); }
bad()  { echo "  BAD  $*"; FAIL=$((FAIL + 1)); }
check_eq() { # desc expected actual
  if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected [$2], got [$3])"; fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "== differential gate comparison =="

cat > "$TMP/baseline.txt" <<'EOF'
# comment line must be ignored
mix credo --strict — code style violations
mix test — test failures

EOF

printf 'mix test — test failures\n' > "$TMP/status_subset.txt"
check_eq "baseline'd failure is tolerated" \
  "" "$(differential_new_failures "$TMP/baseline.txt" "$TMP/status_subset.txt")"

printf 'mix test — test failures\nmix sobelow — security issues found\n' > "$TMP/status_new.txt"
check_eq "new failure is reported" \
  "mix sobelow — security issues found" \
  "$(differential_new_failures "$TMP/baseline.txt" "$TMP/status_new.txt")"

check_eq "missing baseline = absolute mode" \
  "mix test — test failures" \
  "$(differential_new_failures "$TMP/does-not-exist" "$TMP/status_subset.txt")"

: > "$TMP/status_empty.txt"
check_eq "empty status reports nothing" \
  "" "$(differential_new_failures "$TMP/baseline.txt" "$TMP/status_empty.txt")"

check_eq "missing status reports nothing" \
  "" "$(differential_new_failures "$TMP/baseline.txt" "$TMP/no-status-file")"

check_eq "verdict: empty status after failure fails closed" \
  "unknown-failure (quality-full produced no status file)" \
  "$(differential_verdict "$TMP/baseline.txt" "$TMP/status_empty.txt")"

check_eq "verdict: missing status after failure fails closed" \
  "unknown-failure (quality-full produced no status file)" \
  "$(differential_verdict "$TMP/baseline.txt" "$TMP/no-status-file")"

check_eq "verdict: delegates to differential when status present" \
  "mix sobelow — security issues found" \
  "$(differential_verdict "$TMP/baseline.txt" "$TMP/status_new.txt")"

# Format-drift guard: every non-comment baseline line must appear verbatim as a
# fail() literal in quality-full.sh — comm matches exact strings, so drift
# between the two files silently breaks the mechanism in either direction.
DRIFT=0
while IFS= read -r line; do
  [ -z "$line" ] && continue
  case "$line" in "#"*) continue ;; esac
  if ! grep -qF "fail \"$line\"" "$REPO_ROOT/scripts/ci/quality-full.sh"; then
    bad "baseline line not found among quality-full fail() literals: $line"
    DRIFT=1
  fi
done < "$REPO_ROOT/.aiad/baselines/quality-full-main-failures.txt"
[ "$DRIFT" -eq 0 ] && ok "baseline lines match quality-full fail() literals verbatim"

echo ""
echo "  $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
