#!/usr/bin/env bash
# Regression tests for .gitlab-ci/scripts/credo-nmnd-enforcement.sh (CI job
# credo:nmnd:enforcement). A stub `mix` on PATH plays Credo: it can report cleanly, report
# an NMND issue, print compilation lines before the report, run past its budget, and keep
# writing after the timeout signal the way a BEAM does ("SIGTERM received").
#
# What must hold: an NMND issue fails enforce mode; a clean report passes; a --strict run
# that times out falls back to the NMND checks and still decides; when no report is usable
# the gate says NO VERDICT and fails instead of reporting zero violations; and every JSON
# artifact the job uploads stays valid JSON in every case.
#
# Run: bash scripts/ci/test_credo_nmnd_enforcement.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE="$PROJECT_ROOT/.gitlab-ci/scripts/credo-nmnd-enforcement.sh"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/credo-nmnd-test.XXXXXX")"

command -v jq >/dev/null || { echo "jq is required"; exit 2; }
command -v timeout >/dev/null || { echo "GNU timeout is required"; exit 2; }

mkdir -p "$SANDBOX/bin"
cat > "$SANDBOX/bin/mix" <<'STUB'
#!/usr/bin/env bash
# Stub Credo. STUB_FULL / STUB_NMND choose the behaviour of a --strict and an --only run.
mode="$STUB_FULL"
for a in "$@"; do [[ "$a" == "--only" ]] && mode="$STUB_NMND"; done
clean='{"issues": []}'
nmnd='{"issues": [{"check": "Credo.Check.Warning.IoPutsInProduction", "filename": "lib/a.ex"}]}'
case "$mode" in
  clean) echo "$clean" ;;
  nmnd) echo "$nmnd"; exit 8 ;;
  compiling) echo "Compiling 3 files (.ex)"; echo "Generated app"; echo "$clean" ;;
  slow) trap 'echo "03:55:47.642 [notice] SIGTERM received - shutting down"; exit 143' TERM
        sleep 30 & wait ;;
  stubborn) trap 'echo "SIGTERM received, still writing"' TERM; sleep 30 & wait; sleep 30 ;;
  garbage) echo "** (Mix) could not compile dependency"; exit 1 ;;
esac
STUB
chmod +x "$SANDBOX/bin/mix"

# run_gate <label> <want-exit> <full-mode> <nmnd-mode> [grep-pattern]
run_gate() {
  local label="$1" want="$2" full="$3" nmnd="$4" pattern="${5:-}" out dir code=0
  dir="$SANDBOX/run-$PASS-$FAIL"
  mkdir -p "$dir"
  out="$(cd "$dir" && PATH="$SANDBOX/bin:$PATH" STUB_FULL="$full" STUB_NMND="$nmnd" \
    CREDO_TIMEOUT_SECONDS=1 CREDO_NMND_TIMEOUT_SECONDS=1 CREDO_KILL_AFTER_SECONDS=1 \
    bash "$GATE" enforce out 2>&1)" || code=$?
  if [[ "$code" != "$want" ]]; then
    fail "$label: exit $code, want $want"; printf '%s\n' "$out" | tail -15 | sed 's/^/      /'
    return
  fi
  local f
  for f in credo_full_results.json credo_nmnd_results.json nmnd_enforcement_evidence.json; do
    if ! jq empty "$dir/out/$f" >/dev/null 2>&1; then
      fail "$label: $f is not valid JSON"; sed 's/^/      /' "$dir/out/$f"; return
    fi
  done
  if [[ -n "$pattern" ]] && ! grep -qE "$pattern" <<<"$out"; then
    fail "$label: output lacks /$pattern/"; printf '%s\n' "$out" | tail -15 | sed 's/^/      /'
    return
  fi
  pass "$label"
}

echo "credo-nmnd-enforcement.sh"
run_gate "a clean report passes" 0 clean clean "NMND COMPLIANCE: PASSED"
run_gate "an NMND issue fails enforce mode" 1 nmnd nmnd "1 NMND violations detected"
run_gate "compilation lines before the report are skipped" 0 compiling clean "PASSED"
run_gate "--strict timing out falls back to the NMND checks, which decide" 1 slow nmnd \
  "running the NMND checks alone"
run_gate "--strict timing out with clean NMND checks passes" 0 slow clean "PASSED"
run_gate "no usable report anywhere is NO VERDICT, never zero violations" 1 slow slow \
  "NO VERDICT"
run_gate "a process writing after the timeout signal never corrupts the report" 1 stubborn \
  stubborn "NO VERDICT"
run_gate "a failed run without a report falls back, then decides" 0 garbage clean "PASSED"

echo
echo "passed: $PASS, failed: $FAIL"
[[ "$FAIL" -eq 0 ]]
