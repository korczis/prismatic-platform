#!/usr/bin/env bash
# Regression test for scripts/validate-credo-strict-ratchet.sh (GitLab #1643).
#
# Runs offline against a temporary baseline (CREDO_STRICT_BASELINE), so the
# committed baseline is never touched. Most scenarios feed a prepared credo
# report through the CREDO_STRICT_JSON seam. The live-path scenarios put a stub
# `mix` first on PATH instead, so the validator's own timeout handling and its
# reading of credo's stderr run exactly as in a real gate, without starting mix.
#
# The scenarios that matter most are the NO VERDICT ones. A ratchet that reads
# a timed-out, truncated or empty credo run as "0 issues" passes every gate
# while measuring nothing; each of those inputs must exit 2, never 0. A
# validator that defaults the count to 0 fails the "above baseline" case and
# every NO VERDICT case here.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
VALIDATOR="${CREDO_RATCHET_VALIDATOR:-$PROJECT_ROOT/scripts/validate-credo-strict-ratchet.sh}"

PASS=0
FAIL=0
SKIP=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }
skip() { printf '  SKIP %s\n' "$1"; SKIP=$((SKIP + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
BASELINE="$SANDBOX/credo-strict.count"

# report <file> <n>: a credo JSON report with n issues, preceded by compile
# noise the way a real `mix credo --format json` run can be.
report() {
  local file="$1" n="$2" i sep=""
  {
    echo "==> prismatic"
    echo "Compiling 3 files (.ex)"
    printf '{\n  "issues": ['
    for ((i = 0; i < n; i++)); do
      printf '%s{"category": "%s", "check": "Credo.Check.Readability.Specs", "filename": "f.ex"}' \
        "$sep" "$([[ $((i % 2)) -eq 0 ]] && echo readability || echo design)"
      sep=","
    done
    printf ']\n}\n'
  } > "$file"
}

# run <json> [args...]: runs the validator; sets OUT and RC.
run() {
  local json="$1"
  shift
  OUT="$(CREDO_STRICT_JSON="$json" CREDO_STRICT_BASELINE="$BASELINE" "$VALIDATOR" "$@" 2>&1)"
  RC=$?
}

expect_rc() {
  local want="$1" label="$2"
  if [[ "$RC" -eq "$want" ]]; then
    pass "$label (exit $RC)"
  else
    fail "$label: expected exit $want, got $RC; output: $OUT"
  fi
}

printf '\nCredo --strict ratchet\n\n'

if [[ ! -x "$VALIDATOR" ]]; then
  fail "validator not executable: $VALIDATOR"
  printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
  exit 1
fi

report "$SANDBOX/r5.json" 5
report "$SANDBOX/r7.json" 7
report "$SANDBOX/r9.json" 9

echo 7 > "$BASELINE"
run "$SANDBOX/r5.json"
expect_rc 0 "below the baseline passes"

run "$SANDBOX/r7.json"
expect_rc 0 "equal to the baseline passes"
if [[ "$OUT" =~ Baseline:\ +7 && "$OUT" =~ Current:\ +7 ]]; then
  pass "prints parseable Baseline/Current lines"
else
  fail "Baseline/Current lines missing or wrong; output: $OUT"
fi

run "$SANDBOX/r9.json"
expect_rc 1 "above the baseline fails"

# Live path through a stub `mix`: it prints $STUB_REPORT on stdout, optional
# $STUB_STDERR on stderr, optionally sleeps, and exits 2 the way credo does
# when it finds issues. Its arguments are recorded for the positive control.
mkdir -p "$SANDBOX/bin"
cat > "$SANDBOX/bin/mix" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$STUB_ARGS"
cat "$STUB_REPORT"
if [[ -n "${STUB_STDERR:-}" ]]; then printf '%s\n' "$STUB_STDERR" >&2; fi
if [[ -n "${STUB_SLEEP:-}" ]]; then exec sleep "$STUB_SLEEP"; fi
exit 2
STUB
chmod +x "$SANDBOX/bin/mix"

# run_live <report> <stderr text> <sleep seconds> [args...]: sets OUT and RC.
run_live() {
  local report_file="$1" stderr_text="$2" sleep_s="$3"
  shift 3
  OUT="$(env -u CREDO_STRICT_JSON PATH="$SANDBOX/bin:$PATH" \
    CREDO_STRICT_BASELINE="$BASELINE" CREDO_STRICT_TIMEOUT_SECONDS=2 \
    CREDO_STRICT_KILL_AFTER=1 CREDO_STRICT_NICE=0 STUB_ARGS="$SANDBOX/stub.args" \
    STUB_REPORT="$report_file" STUB_STDERR="$stderr_text" STUB_SLEEP="$sleep_s" \
    "$VALIDATOR" "$@" 2>&1)"
  RC=$?
}

PARSE_FAILED='info: Some source files could not be parsed correctly and are excluded:
    1) apps/prismatic/lib/broken.ex'
PARSE_TIMED_OUT='info: Some source files were not parsed in the time allotted:
    1) apps/prismatic/lib/huge.ex'

if ! command -v timeout >/dev/null 2>&1 && ! command -v gtimeout >/dev/null 2>&1; then
  fail "live path needs timeout or gtimeout on PATH; the validator itself refuses without it"
else
  echo 7 > "$BASELINE"
  rm -f "$SANDBOX/stub.args"
  run_live "$SANDBOX/r5.json" "" ""
  expect_rc 0 "live run with a complete report passes (positive control)"
  if [[ "$OUT" =~ Current:\ +5 ]]; then
    pass "live run counted the 5 issues the stub reported"
  else
    fail "live run did not count 5 issues; output: $OUT"
  fi
  if [[ "$(cat "$SANDBOX/stub.args" 2>/dev/null)" == "credo --strict --format json" ]]; then
    pass "live run invoked mix credo --strict --format json"
  else
    fail "live run invoked mix with '$(cat "$SANDBOX/stub.args" 2>/dev/null)'"
  fi

  run_live "$SANDBOX/r5.json" "warning: variable x is unused" ""
  expect_rc 0 "unrelated stderr noise does not block a complete report"

  # Credo leaves out files it cannot parse, or not parse within parse_timeout,
  # and still prints a well-formed report: the lower count is not a measurement.
  run_live "$SANDBOX/r5.json" "$PARSE_FAILED" ""
  expect_rc 2 "report from a run that excluded unparseable files is NO VERDICT"

  run_live "$SANDBOX/r5.json" "$PARSE_TIMED_OUT" ""
  expect_rc 2 "report from a run that excluded timed-out files is NO VERDICT"

  run_live "$SANDBOX/r5.json" "$PARSE_TIMED_OUT" "" --update
  expect_rc 2 "--update on a partial run is NO VERDICT"
  if [[ "$(cat "$BASELINE")" == "7" ]]; then
    pass "partial-run --update left the baseline at 7"
  else
    fail "partial-run --update changed the baseline to '$(cat "$BASELINE")'"
  fi

  # mix fails before credo reports anything (a compile error): no JSON at all.
  printf 'Compiling 3 files (.ex)\n** (CompileError) lib/x.ex:1: undefined function\n' \
    > "$SANDBOX/compile-error.out"
  run_live "$SANDBOX/compile-error.out" "" ""
  expect_rc 2 "live run that printed no report is NO VERDICT"

  # A complete report followed by a hang: the timeout fires, so the run has no
  # verdict even though the JSON on stdout would parse.
  run_live "$SANDBOX/r5.json" "" 30
  expect_rc 2 "run killed by the timeout is NO VERDICT even with a complete report"
  if [[ "$OUT" == *"did not finish"* ]]; then
    pass "timeout NO VERDICT names the timeout"
  else
    fail "timeout NO VERDICT reason missing; output: $OUT"
  fi
fi

run "$SANDBOX/r5.json"
if [[ "$OUT" == *"CREDO_STRICT_JSON"*"not running mix credo"* ]]; then
  pass "a run through the CREDO_STRICT_JSON seam says so"
else
  fail "CREDO_STRICT_JSON seam ran silently; output: $OUT"
fi

run "$SANDBOX/r5.json" --bogus
expect_rc 64 "an unknown mode is a usage error"

# The partial-run notices are matched by text, so they must be the text the
# installed credo prints; a credo upgrade that rewords one fails here.
CREDO_OUTPUT_EX="$PROJECT_ROOT/deps/credo/lib/credo/cli/output.ex"
if [[ -f "$CREDO_OUTPUT_EX" ]]; then
  for notice in 'could not be parsed correctly and are excluded' \
    'were not parsed in the time allotted'; do
    if grep -qF "$notice" "$CREDO_OUTPUT_EX" && grep -qF "$notice" "$VALIDATOR"; then
      pass "credo and the validator both carry the notice '$notice'"
    else
      fail "notice '$notice' is missing from $CREDO_OUTPUT_EX or the validator"
    fi
  done
else
  skip "deps/credo not fetched (mix deps.get): notice text not checked against credo"
fi

# The default baseline is the repository root's, also when the script runs
# from a subdirectory: a copy of the validator in a scratch repository. Git
# variables a hook may have set are dropped, so neither git nor the validator
# is pointed back at the enclosing repository.
GIT_ISOLATE=(env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE -u GIT_COMMON_DIR
  -u CREDO_STRICT_BASELINE)
REPO="$SANDBOX/repo"
mkdir -p "$REPO/scripts" "$REPO/.aiad/baselines" "$REPO/apps/x"
cp "$VALIDATOR" "$REPO/scripts/validate-credo-strict-ratchet.sh"
"${GIT_ISOLATE[@]}" git -C "$REPO" init -q
echo 7 > "$REPO/.aiad/baselines/credo-strict.count"
OUT="$(cd "$REPO/apps/x" && "${GIT_ISOLATE[@]}" CREDO_STRICT_JSON="$SANDBOX/r5.json" \
  "$REPO/scripts/validate-credo-strict-ratchet.sh" 2>&1)"
RC=$?
expect_rc 0 "run from a subdirectory reads the root baseline"
rm -f "$REPO/.aiad/baselines/credo-strict.count"
OUT="$(cd "$REPO/apps/x" && "${GIT_ISOLATE[@]}" CREDO_STRICT_JSON="$SANDBOX/r5.json" \
  "$REPO/scripts/validate-credo-strict-ratchet.sh" --init 2>&1)"
RC=$?
if [[ "$RC" -eq 0 && "$(cat "$REPO/.aiad/baselines/credo-strict.count" 2>/dev/null)" == "5" \
  && ! -e "$REPO/apps/x/.aiad" ]]; then
  pass "--init from a subdirectory writes the root baseline only"
else
  ROOT_BASELINE="$(cat "$REPO/.aiad/baselines/credo-strict.count" 2>/dev/null)"
  fail "--init from a subdirectory: exit $RC, root baseline '$ROOT_BASELINE'; output: $OUT"
fi

# NO VERDICT inputs: each must exit 2, never 0 and never a count.
printf '{\n  "issues": [{"category": "readability", "che' > "$SANDBOX/truncated.json"
run "$SANDBOX/truncated.json"
expect_rc 2 "truncated report is NO VERDICT"

printf 'Compiling 3 files (.ex)\n** (Mix) Could not compile\n' > "$SANDBOX/nojson.json"
run "$SANDBOX/nojson.json"
expect_rc 2 "non-JSON output is NO VERDICT"

: > "$SANDBOX/empty.json"
run "$SANDBOX/empty.json"
expect_rc 2 "empty output is NO VERDICT"

cp "$SANDBOX/r5.json" "$SANDBOX/sigterm.json"
echo "SIGTERM received - shutting down" >> "$SANDBOX/sigterm.json"
run "$SANDBOX/sigterm.json"
expect_rc 2 "report followed by 'SIGTERM received' is NO VERDICT"

printf '{"issues": null}\n' > "$SANDBOX/null.json"
run "$SANDBOX/null.json"
expect_rc 2 "{\"issues\": null} is NO VERDICT"

run "$SANDBOX/does-not-exist.json"
expect_rc 2 "missing prepared report is NO VERDICT"

rm -f "$BASELINE"
run "$SANDBOX/r5.json"
expect_rc 2 "missing baseline is NO VERDICT"

echo "twelve" > "$BASELINE"
run "$SANDBOX/r5.json"
expect_rc 2 "non-numeric baseline is NO VERDICT"

echo "12 13" > "$BASELINE"
run "$SANDBOX/r5.json"
expect_rc 2 "baseline with two numbers is NO VERDICT"

echo 08 > "$BASELINE"
run "$SANDBOX/r5.json"
expect_rc 2 "baseline with a leading zero is NO VERDICT"

# --update only lowers.
echo 7 > "$BASELINE"
run "$SANDBOX/r5.json" --update
expect_rc 0 "--update with a lower count succeeds"
if [[ "$(cat "$BASELINE")" == "5" ]]; then
  pass "--update lowered the baseline to 5"
else
  fail "--update left baseline at '$(cat "$BASELINE")', expected 5"
fi

run "$SANDBOX/r9.json" --update
expect_rc 1 "--update refuses to raise the baseline"
if [[ "$(cat "$BASELINE")" == "5" ]]; then
  pass "refused --update left the baseline at 5"
else
  fail "refused --update changed the baseline to '$(cat "$BASELINE")'"
fi

run "$SANDBOX/truncated.json" --update
expect_rc 2 "--update on an unparseable report is NO VERDICT"
if [[ "$(cat "$BASELINE")" == "5" ]]; then
  pass "NO VERDICT --update left the baseline at 5"
else
  fail "NO VERDICT --update changed the baseline to '$(cat "$BASELINE")'"
fi

# --init writes the first baseline and never overwrites one.
rm -f "$BASELINE"
run "$SANDBOX/r9.json" --init
expect_rc 0 "--init writes a missing baseline"
if [[ "$(cat "$BASELINE" 2>/dev/null)" == "9" ]]; then
  pass "--init wrote 9"
else
  fail "--init wrote '$(cat "$BASELINE" 2>/dev/null)', expected 9"
fi
run "$SANDBOX/r5.json" --init
expect_rc 1 "--init refuses to overwrite an existing baseline"

run "$SANDBOX/truncated.json" --report
expect_rc 2 "--report on an unparseable report is NO VERDICT"

run "$SANDBOX/r5.json" --report
expect_rc 0 "--report succeeds"
if [[ "$OUT" == *readability* && "$OUT" == *design* ]]; then
  pass "--report lists counts by category"
else
  fail "--report output lacks categories: $OUT"
fi

printf '\n%d passed, %d failed, %d skipped\n' "$PASS" "$FAIL" "$SKIP"
[[ "$FAIL" -eq 0 ]]
