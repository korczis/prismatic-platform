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
  # The literal reaches FAILED_STEPS through fail "…" directly, through
  # run_mix_step "<desc>" "…" (its second argument), or through
  # skip_baselined "…" in differential mode. Any of the three forms keeps the
  # contract; what must never happen is a baseline line with no producer.
  if ! grep -qF "fail \"$line\"" "$REPO_ROOT/scripts/ci/quality-full.sh" &&
     ! grep -qF "\" \"$line\" " "$REPO_ROOT/scripts/ci/quality-full.sh" &&
     ! grep -qF "skip_baselined \"$line\"" "$REPO_ROOT/scripts/ci/quality-full.sh"; then
    bad "baseline line not found among quality-full fail() literals: $line"
    DRIFT=1
  fi
done < "$REPO_ROOT/.aiad/baselines/quality-full-main-failures.txt"
[ "$DRIFT" -eq 0 ] && ok "baseline lines match quality-full fail() literals verbatim"

# Differential-mode skip of baselined steps: a step already in the baseline is
# not executed, but it IS recorded as failing in the status file, so the
# ratchet never shrinks by accident and the verdict is unchanged. Proven with a
# stub `mix` that records every task it is asked to run.
echo ""
echo "== baselined steps are skipped in differential mode =="
STUB="$TMP/stubbin"; mkdir -p "$STUB"
cat > "$STUB/mix" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${MIX_CALLS:?}"
exit 0
EOF
chmod +x "$STUB/mix"
STUBREPO="$TMP/stubrepo"; mkdir -p "$STUBREPO"
( cd "$STUBREPO" && git init -q && touch mix.exs && git add mix.exs && git -c user.email=t@t -c user.name=t commit -qm init )
cp "$REPO_ROOT/scripts/ci/quality-full.sh" "$STUBREPO/quality-full.sh"
printf 'mix quality.gates\nmix test — test failures\n' > "$TMP/baseline_skip.txt"

MIX_CALLS="$TMP/calls_diff.txt"; : > "$MIX_CALLS"
( cd "$STUBREPO" && PATH="$STUB:$PATH" MIX_CALLS="$MIX_CALLS" QUALITY_STATUS_FILE="$TMP/status_skip.txt" \
    QUALITY_BASELINE_FILE="$TMP/baseline_skip.txt" bash ./quality-full.sh >/dev/null 2>&1 ) || true
if ! grep -q '^quality.gates' "$MIX_CALLS" && ! grep -q '^test ' "$MIX_CALLS"; then
  ok "differential mode did not execute the two baselined steps"
else
  bad "differential mode executed a baselined step: $(grep -E '^(quality.gates|test )' "$MIX_CALLS" | head -2 | tr '\n' ';')"
fi
if grep -q '^check.precommit' "$MIX_CALLS" && grep -q '^credo --strict' "$MIX_CALLS"; then
  ok "non-baselined steps still executed"
else
  bad "a non-baselined step was not executed: $(tr '\n' ';' < "$MIX_CALLS")"
fi
check_eq "skipped steps are recorded as failing in the status file" \
  "$(printf 'mix quality.gates\nmix test — test failures')" \
  "$(grep -E 'quality.gates|mix test' "$TMP/status_skip.txt" | tr -d '\r')"

MIX_CALLS="$TMP/calls_full.txt"; : > "$MIX_CALLS"
( cd "$STUBREPO" && PATH="$STUB:$PATH" MIX_CALLS="$MIX_CALLS" QUALITY_STATUS_FILE="$TMP/status_run.txt" \
    QUALITY_BASELINE_FILE="$TMP/baseline_skip.txt" QUALITY_FULL_RUN_BASELINED=1 bash ./quality-full.sh >/dev/null 2>&1 ) || true
if grep -q '^quality.gates' "$MIX_CALLS"; then
  ok "QUALITY_FULL_RUN_BASELINED=1 executes baselined steps again"
else
  bad "QUALITY_FULL_RUN_BASELINED=1 did not execute quality.gates"
fi

MIX_CALLS="$TMP/calls_nostatus.txt"; : > "$MIX_CALLS"
( cd "$STUBREPO" && PATH="$STUB:$PATH" MIX_CALLS="$MIX_CALLS" \
    QUALITY_BASELINE_FILE="$TMP/baseline_skip.txt" bash ./quality-full.sh >/dev/null 2>&1 ) || true
if grep -q '^quality.gates' "$MIX_CALLS"; then
  ok "without QUALITY_STATUS_FILE (absolute mode) nothing is skipped"
else
  bad "absolute mode skipped quality.gates"
fi

echo ""
echo "  $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
