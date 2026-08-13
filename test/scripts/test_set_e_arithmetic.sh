#!/usr/bin/env bash
# Regression: `((var++))` as a statement under `set -e` silently aborts the
# script, and the ratchet that now guards against it must actually catch a new
# occurrence.
#
# 🇨🇿 Proč: `((expr))` vrací nenulový status, když se výraz vyhodnotí na 0.
# Post-inkrement vrací hodnotu PŘED zvýšením, takže první `((count++))` nad
# čítačem inicializovaným na 0 vrací 0 → pod `set -e` skript v tom místě umře.
# Tiše. Ve čtyřech doložených případech to shodilo právě tu infrastrukturu,
# která měla něco vynucovat (emergency skripty, dx plugin, pre-push AI review,
# parser výstupu review).
#
# This test does two things the ratchet alone cannot:
#   1. demonstrates the underlying shell behaviour, so the rule is grounded in
#      an executed fact rather than a claim in a comment;
#   2. drives the detector over purpose-built fixtures, including the shapes it
#      must NOT flag, so a detector that matches everything (or nothing) fails.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
VALIDATOR="$PROJECT_ROOT/scripts/validate-set-e-arithmetic.sh"

PASS=0
FAIL=0

pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

printf '\n🧮 set -e arithmetic guard\n\n'

SANDBOX="$(mktemp -d)"

# ── 1. The behaviour the rule is about ──────────────────────────────────────
printf 'Underlying shell behaviour\n'

cat > "$SANDBOX/victim.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
count=0
((count++))
echo "REACHED_END"
EOF
chmod +x "$SANDBOX/victim.sh"

out="$("$SANDBOX/victim.sh" 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" != *REACHED_END* ]]; then
    pass "((count++)) on a zero counter aborts under set -e (exit=$rc)"
else
    fail "expected an abort before REACHED_END; got rc=$rc out='$out'"
fi

cat > "$SANDBOX/fixed.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
count=0
count=$((count + 1))
echo "REACHED_END:$count"
EOF
chmod +x "$SANDBOX/fixed.sh"

out="$("$SANDBOX/fixed.sh" 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == "REACHED_END:1" ]]; then
    pass "count=\$((count + 1)) survives and increments"
else
    fail "expected REACHED_END:1 at exit 0; got rc=$rc out='$out'"
fi

# The counter that starts at 1 is safe — and is exactly the reasoning that has
# to stop being load-bearing, which is why the detector flags it anyway.
cat > "$SANDBOX/safe_but_flagged.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
attempt=1
((attempt++))
echo "REACHED_END:$attempt"
EOF
chmod +x "$SANDBOX/safe_but_flagged.sh"

out="$("$SANDBOX/safe_but_flagged.sh" 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -eq 0 ]]; then
    pass "a counter starting at 1 does NOT abort (why 'it's fine here' recurs)"
else
    fail "expected survival for attempt=1; got rc=$rc"
fi

# The shape the first detector missed: a helper whose counter shares the line.
cat > "$SANDBOX/oneliner_victim.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
PASSED=0
log_ok() { echo "ok: $1"; ((PASSED++)); }
log_ok "first"
log_ok "second"
echo "REACHED_END"
EOF
chmod +x "$SANDBOX/oneliner_victim.sh"

out="$("$SANDBOX/oneliner_victim.sh" 2>&1)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" == *"ok: first"* && "$out" != *"ok: second"* ]]; then
    pass "a one-line helper dies on its FIRST call (exit=$rc)"
else
    fail "expected death after the first call; got rc=$rc out='$out'"
fi

# ── 2. The detector ─────────────────────────────────────────────────────────
printf '\nDetector fixtures\n'

FIXTURES="$SANDBOX/scripts"
mkdir -p "$FIXTURES"

# Must be flagged: bare statement in an errexit script.
cat > "$FIXTURES/bad.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
n=0
((n++))
EOF

# Must be flagged: the single-line helper, which is the shape the first version
# of this detector missed entirely. scripts/test-cli-integration.sh died on its
# first log_success and printed not one checkmark.
cat > "$FIXTURES/oneliner.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
PASSED=0
log_ok() { echo "ok: $1"; ((PASSED++)); }
EOF

# Must NOT be flagged: no errexit, so nothing can abort.
cat > "$FIXTURES/no_errexit.sh" <<'EOF'
#!/usr/bin/env bash
n=0
((n++))
EOF

# Must NOT be flagged: status consumed by a condition, set -e does not fire.
cat > "$FIXTURES/guarded.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
n=0
if ((n++)); then :; fi
((n++)) || true
EOF

# Must NOT be flagged: already in the safe form.
cat > "$FIXTURES/good.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
n=0
n=$((n + 1))
EOF

readonly PATTERN='(^|[;{]|\bthen\b|\bdo\b|\belse\b)[[:space:]]*\(\([a-zA-Z_][a-zA-Z0-9_]*(\+\+|--)\)\)[[:space:]]*($|[;}])'

check_fixture() {
    local file="$1" expect="$2" label="$3"
    local errexit=no hits=0

    grep -qE '^[[:space:]]*set[[:space:]]+-[a-z]*e' "$file" && errexit=yes
    if [[ "$errexit" == yes ]]; then
        hits="$(grep -cE "$PATTERN" "$file" || true)"
    fi

    if [[ "$hits" -gt 0 ]]; then
        [[ "$expect" == flag ]] && pass "$label" || fail "$label (flagged, should not be)"
    else
        [[ "$expect" == clean ]] && pass "$label" || fail "$label (not flagged, should be)"
    fi
}

check_fixture "$FIXTURES/bad.sh"        flag  "bare ((n++)) under set -e is flagged"
check_fixture "$FIXTURES/oneliner.sh"   flag  "((n++)) sharing a line with other statements is flagged"
check_fixture "$FIXTURES/no_errexit.sh" clean "((n++)) without set -e is ignored"
check_fixture "$FIXTURES/guarded.sh"    clean "((n++)) in a condition or with || true is ignored"
check_fixture "$FIXTURES/good.sh"       clean "n=\$((n + 1)) is ignored"

# ── 3. The ratchet ──────────────────────────────────────────────────────────
printf '\nRatchet behaviour\n'

if [[ -x "$VALIDATOR" ]]; then
    pass "validator exists and is executable"
else
    fail "validator missing or not executable: $VALIDATOR"
fi

if "$VALIDATOR" >/dev/null 2>&1; then
    pass "repository is at or below its baseline"
else
    fail "validator reports a regression against the baseline"
fi

# A ratchet nothing invokes is documentation. Pin the wiring, not just the
# script: the first version of this change added a `just` recipe that no hook,
# CI job, or aggregate target ever called.
if grep -q 'validate-set-e-arithmetic.sh check' "$PROJECT_ROOT/mix.exs"; then
    pass "wired into mix.exs aliases"
else
    fail "not referenced from mix.exs — the ratchet would never run"
fi

wired_aliases="$(grep -c 'validate-set-e-arithmetic.sh check' "$PROJECT_ROOT/mix.exs" || true)"
if [[ "$wired_aliases" -ge 2 ]]; then
    pass "wired into both check.precommit and check.ci ($wired_aliases sites)"
else
    fail "only $wired_aliases mix.exs site(s); expected check.precommit and check.ci"
fi

# The scan must not silently cover a subset. .gitlab-ci/scripts/ carries ~14
# occurrences and was invisible to the first version of the scanner.
listing="$("$VALIDATOR" --list 2>/dev/null || true)"
for dir in .gitlab-ci/scripts/ apps/ scripts/; do
    if printf '%s' "$listing" | grep -q "^$dir"; then
        pass "scan reaches $dir"
    else
        fail "scan does not reach $dir — coverage is narrower than it reads"
    fi
done

# The gate-path files this sweep fixed must stay clean regardless of baseline.
for f in scripts/ai_review_parser.sh scripts/lib/steroid.sh \
         scripts/lib/common.sh scripts/hooks/install.sh \
         scripts/test-cli-integration.sh scripts/leon/test_leon.sh \
         .githooks/pre-push-ai-review; do
    if [[ ! -f "$PROJECT_ROOT/$f" ]]; then
        fail "expected file missing: $f"
    elif grep -qE "$PATTERN" "$PROJECT_ROOT/$f"; then
        fail "$f reintroduced ((var++)) under set -e"
    else
        pass "$f stays free of the pattern"
    fi
done

printf '\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n'
printf '  %s passed, %s failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
