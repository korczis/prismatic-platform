#!/usr/bin/env bash
#
# Regression test: the AIAD gate retries infrastructure failures ONLY.
#
# 🇨🇿 Proč tento test existuje:
#   Brána je fail-closed (contract §3). Retry v ní je proto nebezpečná věc: kdyby
#   opakovala i verdikt, stačilo by commitovat dokola, až review náhodou projde —
#   bypass, jen pomalejší. Retry tedy smí chytat výhradně infrastrukturní selhání
#   (124/137 timeout, 3 chyba prostředí), zatímco FAIL (1|2) musí projít napoprvé.
#
#   Druhá půlka testu hlídá rozpočet. Brána si nastavovala vlastní časový limit,
#   ale NEEXPORTOVALA ho, takže potomek `ai_review.sh` jel na svých 120 s a review
#   trvající 132 s se vracela jako chyba konfigurace (exit 3), ne jako timeout.
#   Zvyšování `AIAD_GATE_AI_TIMEOUT` tím nemělo žádný efekt a retry by ten limit
#   jen třikrát po sobě znovu narazila.
#
# Behavioural, not grep-based: each case runs the real gate against a stub
# ai_review.sh that records every invocation, so the assertions are about what
# the gate actually did.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

GATE_RUNNER="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

# Build a throwaway repo containing the real gate plus a stub review script.
#
# The gate derives AI_REVIEW_SCRIPT from the git toplevel and marks it readonly,
# so it cannot be pointed elsewhere by env. A scratch repo is the supported way
# to substitute the child, and it keeps the test from touching the real ledger,
# reports or audit trail.
make_sandbox() {
  local stub_exit="$1"
  local stub_sleep="${2:-0}"
  local sandbox
  sandbox="$(mktemp -d)"

  git -C "$sandbox" init --quiet
  mkdir -p "$sandbox/scripts/hooks" "$sandbox/.aiad/reports/commit-gate" "$sandbox/.aiad/audit"
  cp "$GATE_RUNNER" "$sandbox/scripts/hooks/aiad-commit-gate.sh"

  # Stub review: appends one line per call, echoes the timeout it inherited, and
  # exits with the code under test.
  cat >"$sandbox/scripts/ai_review.sh" <<STUB
#!/usr/bin/env bash
echo "\${AI_REVIEW_TIMEOUT:-unset}" >> "$sandbox/calls.log"
sleep $stub_sleep
exit $stub_exit
STUB
  chmod +x "$sandbox/scripts/ai_review.sh"

  printf '%s' "$sandbox"
}

# Run the gate in a sandbox and echo how many times the stub was called.
run_gate() {
  local sandbox="$1"
  shift
  (
    cd "$sandbox" || exit 99
    env "$@" bash scripts/hooks/aiad-commit-gate.sh >/dev/null 2>&1
  )
  wc -l <"$sandbox/calls.log" | tr -d ' '
}

# As above, but echo "<calls> <gate_exit_code>" so a verdict can be asserted.
run_gate_rc() {
  local sandbox="$1"
  shift
  local rc=0
  (
    cd "$sandbox" || exit 99
    env "$@" bash scripts/hooks/aiad-commit-gate.sh >/dev/null 2>&1
  ) || rc=$?
  printf '%s %s' "$(wc -l <"$sandbox/calls.log" | tr -d ' ')" "$rc"
}

printf '\n🔁 AIAD commit gate — retry policy\n\n'

# --- 1. transient exit 3 is retried up to the configured attempt count --------
sandbox="$(make_sandbox 3)"
calls="$(run_gate "$sandbox" AIAD_GATE_AI_ATTEMPTS=3 AIAD_GATE_AI_RETRY_DELAY=0)"
if [[ "$calls" == "3" ]]; then
  pass "exit 3 (config error) retried: 3 attempts"
else
  fail "exit 3 should be retried 3x, ran ${calls}x"
fi
rm -rf "$sandbox"

# --- 2. a FAIL verdict is NOT retried ----------------------------------------
# The load-bearing assertion of this file. If it ever goes green with calls > 1,
# the gate has become re-rollable and the review stops being a gate.
sandbox="$(make_sandbox 1)"
calls="$(run_gate "$sandbox" AIAD_GATE_AI_ATTEMPTS=3 AIAD_GATE_AI_RETRY_DELAY=0)"
if [[ "$calls" == "1" ]]; then
  pass "exit 1 (FAIL verdict) not retried: 1 attempt"
else
  fail "a FAIL verdict must never be retried, ran ${calls}x — the gate is re-rollable"
fi
rm -rf "$sandbox"

# --- 3. a PASS is not retried either -----------------------------------------
sandbox="$(make_sandbox 0)"
calls="$(run_gate "$sandbox" AIAD_GATE_AI_ATTEMPTS=3 AIAD_GATE_AI_RETRY_DELAY=0)"
if [[ "$calls" == "1" ]]; then
  pass "exit 0 (PASS) not retried: 1 attempt"
else
  fail "a PASS must not be re-run, ran ${calls}x"
fi
rm -rf "$sandbox"

# --- 4. retry can be switched off --------------------------------------------
sandbox="$(make_sandbox 3)"
calls="$(run_gate "$sandbox" AIAD_GATE_AI_ATTEMPTS=1 AIAD_GATE_AI_RETRY_DELAY=0)"
if [[ "$calls" == "1" ]]; then
  pass "AIAD_GATE_AI_ATTEMPTS=1 disables retry"
else
  fail "AIAD_GATE_AI_ATTEMPTS=1 should run once, ran ${calls}x"
fi
rm -rf "$sandbox"

# --- 5. the budget reaches the child ------------------------------------------
# The defect this guards: the gate set its budget but never exported it, so the
# child silently used its own 120 s default and undershot the gate.
sandbox="$(make_sandbox 0)"
run_gate "$sandbox" AIAD_GATE_AI_TIMEOUT=477 AIAD_GATE_AI_RETRY_DELAY=0 >/dev/null
seen="$(head -1 "$sandbox/calls.log")"
if [[ "$seen" == "477" ]]; then
  pass "AIAD_GATE_AI_TIMEOUT reaches ai_review.sh as AI_REVIEW_TIMEOUT"
else
  fail "child saw AI_REVIEW_TIMEOUT='${seen}', expected 477 — budget is not exported"
fi
rm -rf "$sandbox"

# --- 6. the deadline cuts retries short ---------------------------------------
# ai_review.sh returns 3 both for a fast config failure and for its own timeout,
# so the gate cannot tell them apart by exit code. Retrying stays right (a real
# run passed on its third attempt), but attempts x budget alone would hold a
# commit for ~16 min with the shipped defaults. Each attempt here burns 2s
# against a 3s deadline, so only the first fits and the second is never started.
sandbox="$(make_sandbox 3 2)"
calls="$(run_gate "$sandbox" \
  AIAD_GATE_AI_ATTEMPTS=5 \
  AIAD_GATE_AI_RETRY_DELAY=0 \
  AIAD_GATE_AI_TIMEOUT=2 \
  AIAD_GATE_AI_DEADLINE=3)"
if [[ "$calls" == "1" ]]; then
  pass "deadline stops retrying: 1 attempt of an allowed 5"
else
  fail "deadline should have stopped after 1 attempt, ran ${calls}x"
fi
rm -rf "$sandbox"

# Same stub, deadline wide enough for every attempt — proves the cut above came
# from the deadline and not from the stub or the budget.
sandbox="$(make_sandbox 3 2)"
calls="$(run_gate "$sandbox" \
  AIAD_GATE_AI_ATTEMPTS=3 \
  AIAD_GATE_AI_RETRY_DELAY=0 \
  AIAD_GATE_AI_TIMEOUT=2 \
  AIAD_GATE_AI_DEADLINE=600)"
if [[ "$calls" == "3" ]]; then
  pass "a wide deadline leaves all 3 attempts intact"
else
  fail "with a wide deadline all 3 attempts should run, ran ${calls}x"
fi
rm -rf "$sandbox"

# --- 7. the outer timeout fires and yields a TIMEOUT verdict -------------------
# Everything above lets the stub exit on its own, so rc is always the stub's
# code and the outer `timeout` wrapper never fires. Here the stub outlives
# budget + grace (1 + 1 = 2s vs a 10s sleep), so the wrapper kills it, rc is
# 124, and the gate must report TIMEOUT (exit 14) rather than a review verdict.
sandbox="$(make_sandbox 0 10)"
result="$(run_gate_rc "$sandbox" \
  AIAD_GATE_AI_ATTEMPTS=1 \
  AIAD_GATE_AI_RETRY_DELAY=0 \
  AIAD_GATE_AI_TIMEOUT=1 \
  AIAD_GATE_AI_GRACE=1 \
  AIAD_GATE_AI_DEADLINE=600)"
if [[ "${result#* }" == "14" ]]; then
  pass "outer timeout kill produces a TIMEOUT verdict (exit 14)"
else
  fail "a killed review should exit 14 (TIMEOUT), got '${result#* }'"
fi
rm -rf "$sandbox"

# --- 8. a killed review is retried like any other transient failure ------------
sandbox="$(make_sandbox 0 10)"
calls="$(run_gate "$sandbox" \
  AIAD_GATE_AI_ATTEMPTS=3 \
  AIAD_GATE_AI_RETRY_DELAY=0 \
  AIAD_GATE_AI_TIMEOUT=1 \
  AIAD_GATE_AI_GRACE=1 \
  AIAD_GATE_AI_DEADLINE=600)"
if [[ "$calls" == "3" ]]; then
  pass "rc=124 from the outer timeout is retried: 3 attempts"
else
  fail "a killed review should be retried 3x, ran ${calls}x"
fi
rm -rf "$sandbox"

# --- 9. the default budget clears a measured real review ----------------------
# A 16 KB staged diff measured 132 s. A default below that makes every
# non-trivial commit time out, and retry would just burn the budget three times.
default_budget="$(grep -oE 'AI_REVIEW_BUDGET="\$\{AIAD_GATE_AI_TIMEOUT:-[0-9]+\}"' "$GATE_RUNNER" |
  grep -oE '[0-9]+\}' | tr -d '}')"
if [[ -n "$default_budget" && "$default_budget" -ge 180 ]]; then
  pass "default AI review budget ${default_budget}s clears the 132s measured cost"
else
  fail "default AI review budget '${default_budget}' is under the measured 132s review cost"
fi

printf '\n'
if [[ $failures -eq 0 ]]; then
  printf '✅ retry policy intact\n\n'
  exit 0
fi
printf '❌ %d check(s) failed\n\n' "$failures"
exit 1
