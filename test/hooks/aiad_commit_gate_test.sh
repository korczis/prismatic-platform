#!/usr/bin/env bash
#
# test/hooks/aiad_commit_gate_test.sh
#
# Regression suite for the AIAD Commit Gate enforcement contract.
# Contract: docs/ai-review/ENFORCEMENT_CONTRACT.md
#
# Every test creates an isolated temp git repo. No test mutates the working repo.
#
# Exit code: 0 if all tests pass, 1 if any test fails.

set -Eeuo pipefail

# Drop inherited git location vars before any test touches a repo. The header
# above promises no test mutates the working repo, and that only held while the
# caller left these unset: a commit driven through a private GIT_INDEX_FILE had
# the fixture's `git add a.txt` land in ITS index, pointing at a blob that lived
# only in a temp repo, and failed with "invalid object … for 'a.txt' / Error
# building trees" once that temp dir was cleaned up.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

GATE="$REPO_ROOT/scripts/hooks/aiad-commit-gate.sh"
OVERRIDE="$REPO_ROOT/scripts/hooks/aiad-override-policy.sh"
MARKER="$REPO_ROOT/.githooks/pre-push-aiad-gate-marker"
SCANNER="$REPO_ROOT/scripts/check-aiad-enforcement.sh"

if [[ -t 1 ]]; then
  RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; NC=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; NC=''
fi

passed=0
failed=0
fail_log=()

pass() { passed=$((passed + 1)); printf '  %s✓%s %s\n' "$GREEN" "$NC" "$1"; }
fail() { failed=$((failed + 1)); fail_log+=("$1"); printf '  %s✗%s %s\n' "$RED" "$NC" "$1"; }

# Each test creates a temp dir and cleans up on exit.
# Commit creation uses plumbing (write-tree + commit-tree + update-ref) to avoid
# accidental capture by environment-level commit-blocking hooks.
make_repo() {
  local name="$1"
  local d
  d="$(mktemp -d -t "aiad-gate-${name}.XXXXXX")"
  (
    cd "$d"
    /usr/bin/git init -q -b main
    /usr/bin/git config user.email "test@example.com"
    /usr/bin/git config user.name "Tester"
    /usr/bin/git config commit.gpgsign false
    mkdir -p .aiad/audit .aiad/reports/commit-gate
    echo "hello" > a.txt
    /usr/bin/git add a.txt
    local tree commit
    tree="$(/usr/bin/git write-tree)"
    commit="$(printf 'init\n' | /usr/bin/git commit-tree "$tree")"
    /usr/bin/git update-ref HEAD "$commit"
  )
  printf '%s' "$d"
}

# Create a commit with a custom message in an existing repo (uses plumbing).
fixture_commit() {
  local repo="$1"
  local msg="$2"
  (
    cd "$repo"
    /usr/bin/git add -A
    local tree commit parent
    tree="$(/usr/bin/git write-tree)"
    parent="$(/usr/bin/git rev-parse HEAD 2>/dev/null || true)"
    if [[ -n "$parent" ]]; then
      commit="$(printf '%s\n' "$msg" | /usr/bin/git commit-tree "$tree" -p "$parent")"
    else
      commit="$(printf '%s\n' "$msg" | /usr/bin/git commit-tree "$tree")"
    fi
    /usr/bin/git update-ref HEAD "$commit"
    printf '%s' "$commit"
  )
}

cleanup() {
  if [[ -n "${WORKDIR:-}" && -d "$WORKDIR" ]]; then
    rm -rf "$WORKDIR"
  fi
}
trap cleanup EXIT

# ---------------------------------------------------------------------------
# Pre-flight: required artifacts exist
# ---------------------------------------------------------------------------

[[ -x "$GATE" ]]     || { printf '%sFATAL%s: gate runner missing at %s\n' "$RED" "$NC" "$GATE";    exit 2; }
[[ -x "$OVERRIDE" ]] || { printf '%sFATAL%s: override policy missing at %s\n' "$RED" "$NC" "$OVERRIDE"; exit 2; }
[[ -x "$MARKER" ]]   || { printf '%sFATAL%s: marker sentinel missing at %s\n' "$RED" "$NC" "$MARKER"; exit 2; }
[[ -x "$SCANNER" ]]  || { printf '%sFATAL%s: scanner missing at %s\n' "$RED" "$NC" "$SCANNER";    exit 2; }

# ---------------------------------------------------------------------------
# Build a fake AI review script (controllable via env var FAKE_AI_REVIEW_RC).
# ---------------------------------------------------------------------------

install_fake_ai_review() {
  local repo="$1"
  local rc="${2:-0}"
  local sleep_s="${3:-0}"
  mkdir -p "$repo/scripts"
  cat > "$repo/scripts/ai_review.sh" <<EOF
#!/usr/bin/env bash
sleep $sleep_s
exit $rc
EOF
  chmod +x "$repo/scripts/ai_review.sh"
}

# A fake gate runner that points at the real one but with PROJECT_ROOT
# pinned to the temp repo (the runner uses git rev-parse --show-toplevel).
run_gate_in() {
  local repo="$1"; shift
  (cd "$repo" && AIAD_GATE_DOCTRINE=skip "$GATE" "$@")
}

# ---------------------------------------------------------------------------
# Test 1: AI review PASS permits commit (gate exits 0, no commit mutated)
# ---------------------------------------------------------------------------

t1() {
  WORKDIR="$(make_repo t1)"
  install_fake_ai_review "$WORKDIR" 0
  local sha_before
  sha_before="$(cd "$WORKDIR" && git rev-parse HEAD)"
  set +e
  run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  local sha_after
  sha_after="$(cd "$WORKDIR" && git rev-parse HEAD)"
  if [[ "$rc" -eq 0 && "$sha_before" == "$sha_after" ]]; then
    pass "T1: AI review PASS → gate exits 0, no commit created"
  else
    fail "T1: expected rc=0 and unchanged HEAD; got rc=$rc, sha_before=$sha_before sha_after=$sha_after"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 2: AI review FAIL blocks commit (rc=10, no commit)
# ---------------------------------------------------------------------------

t2() {
  WORKDIR="$(make_repo t2)"
  install_fake_ai_review "$WORKDIR" 1
  local sha_before
  sha_before="$(cd "$WORKDIR" && git rev-parse HEAD)"
  set +e
  run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  local sha_after
  sha_after="$(cd "$WORKDIR" && git rev-parse HEAD)"
  if [[ "$rc" -eq 10 && "$sha_before" == "$sha_after" ]]; then
    pass "T2: AI review FAIL → gate exits 10, HEAD unchanged"
  else
    fail "T2: expected rc=10 and unchanged HEAD; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 3: AI review unexpected exit blocks commit
# ---------------------------------------------------------------------------

t3() {
  WORKDIR="$(make_repo t3)"
  install_fake_ai_review "$WORKDIR" 99
  set +e
  run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  if [[ "$rc" -eq 10 ]]; then
    pass "T3: AI review unexpected exit (99) → gate exits 10"
  else
    fail "T3: expected rc=10 for unexpected exit; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 4: Missing AI review script → MISSING (rc=12)
# ---------------------------------------------------------------------------

t4() {
  WORKDIR="$(make_repo t4)"
  # Do not install fake script
  set +e
  run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  if [[ "$rc" -eq 12 ]]; then
    pass "T4: missing ai_review.sh → gate exits 12 (MISSING)"
  else
    fail "T4: expected rc=12 for missing AI review; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 5: AI review configuration error (exit 3) → blocks (rc=12 per contract)
# ---------------------------------------------------------------------------

t5() {
  WORKDIR="$(make_repo t5)"
  install_fake_ai_review "$WORKDIR" 3
  set +e
  run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  if [[ "$rc" -eq 12 ]]; then
    pass "T5: AI review config error (exit 3) → gate exits 12 (fail closed)"
  else
    fail "T5: expected rc=12 for config error; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 6: AI review timeout → TIMEOUT (rc=14)
# ---------------------------------------------------------------------------

t6() {
  WORKDIR="$(make_repo t6)"
  install_fake_ai_review "$WORKDIR" 0 5
  set +e
  # AIAD_GATE_AI_TIMEOUT is the whole-review budget and is honoured verbatim, so
  # 1s against the stub's 5s sleep makes `_run_with_deadline` fire and the gate
  # report TIMEOUT. Per-attempt sizing lives in AIAD_GATE_AI_ATTEMPT_TIMEOUT and
  # is irrelevant here — the assertion is about the TIMEOUT verdict.
  AIAD_GATE_AI_TIMEOUT=1 run_gate_in "$WORKDIR" >/dev/null 2>&1
  local rc=$?
  set -e
  if [[ "$rc" -eq 14 ]]; then
    pass "T6: AI review exceeds timeout → gate exits 14 (TIMEOUT)"
  else
    fail "T6: expected rc=14 for timeout; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 7: Override without env var → blocks
# ---------------------------------------------------------------------------

t7() {
  WORKDIR="$(make_repo t7)"
  install_fake_ai_review "$WORKDIR" 1
  # Write commit message with trailers but DO NOT set AIAD_ALLOW_COMMIT_OVERRIDE
  mkdir -p "$WORKDIR/.git"
  cat > "$WORKDIR/.git/COMMIT_EDITMSG" <<EOF
fix: emergency hotfix

AIAD-Override: INC-123
AIAD-Override-Reason: critical production incident with three-line evidence
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review
EOF
  set +e
  (cd "$WORKDIR" && "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 15 ]]; then
    pass "T7: override trailers without env var → rejected (rc=15)"
  else
    fail "T7: expected rc=15 without env var; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 8: Env var without trailers → blocks
# ---------------------------------------------------------------------------

t8() {
  WORKDIR="$(make_repo t8)"
  install_fake_ai_review "$WORKDIR" 1
  mkdir -p "$WORKDIR/.git"
  echo "fix: bug" > "$WORKDIR/.git/COMMIT_EDITMSG"
  set +e
  (cd "$WORKDIR" && AIAD_ALLOW_COMMIT_OVERRIDE=1 "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 15 ]]; then
    pass "T8: env var without trailers → rejected (rc=15)"
  else
    fail "T8: expected rc=15 without trailers; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 9: Override on protected branch → blocks (rc=17)
# ---------------------------------------------------------------------------

t9() {
  WORKDIR="$(make_repo t9)"
  install_fake_ai_review "$WORKDIR" 1
  # Force protected branch via env helper
  mkdir -p "$WORKDIR/.git"
  cat > "$WORKDIR/.git/COMMIT_EDITMSG" <<EOF
fix: thing

AIAD-Override: INC-1
AIAD-Override-Reason: documented incident reason exceeding min length
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review
EOF
  set +e
  (cd "$WORKDIR" && AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=main \
    "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 17 ]]; then
    pass "T9: override on protected branch (main) → rejected (rc=17)"
  else
    fail "T9: expected rc=17 on protected branch; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 10: Override for forbidden scope (seal) → blocks
# ---------------------------------------------------------------------------

t10() {
  WORKDIR="$(make_repo t10)"
  install_fake_ai_review "$WORKDIR" 1
  mkdir -p "$WORKDIR/.git"
  cat > "$WORKDIR/.git/COMMIT_EDITMSG" <<EOF
fix: thing

AIAD-Override: INC-1
AIAD-Override-Reason: documented incident reason exceeding min length
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: seal,ai-review
EOF
  set +e
  (cd "$WORKDIR" && AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x \
    "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 15 ]]; then
    pass "T10: override for forbidden scope (seal) → rejected (rc=15)"
  else
    fail "T10: expected rc=15 for forbidden scope; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 11: Valid override on non-protected branch with allowed scope → accepted
# ---------------------------------------------------------------------------

t11() {
  WORKDIR="$(make_repo t11)"
  install_fake_ai_review "$WORKDIR" 1
  mkdir -p "$WORKDIR/.git"
  cat > "$WORKDIR/.git/COMMIT_EDITMSG" <<EOF
fix: thing

AIAD-Override: INC-1
AIAD-Override-Reason: documented incident reason exceeding min length
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review
EOF
  set +e
  (cd "$WORKDIR" && AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x \
    "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 0 ]]; then
    if [[ -s "$WORKDIR/.aiad/audit/overrides.jsonl" ]]; then
      pass "T11: valid override accepted (rc=0) and audit ledger updated"
    else
      fail "T11: override accepted but audit ledger empty"
    fi
  else
    fail "T11: expected rc=0 for valid override; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 12: Override reason too short → blocks
# ---------------------------------------------------------------------------

t12() {
  WORKDIR="$(make_repo t12)"
  install_fake_ai_review "$WORKDIR" 1
  mkdir -p "$WORKDIR/.git"
  cat > "$WORKDIR/.git/COMMIT_EDITMSG" <<EOF
fix: thing

AIAD-Override: INC-1
AIAD-Override-Reason: too short
AIAD-Override-Approver: korczis <korczis@example.com>
AIAD-Override-Scope: ai-review
EOF
  set +e
  (cd "$WORKDIR" && AIAD_ALLOW_COMMIT_OVERRIDE=1 AIAD_OVERRIDE_BRANCH=feature/x \
    "$OVERRIDE" --context=pre-commit >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 15 ]]; then
    pass "T12: override reason below min length → rejected (rc=15)"
  else
    fail "T12: expected rc=15 for short reason; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 13: Pre-push marker sentinel rejects commit without marker
# ---------------------------------------------------------------------------

t13() {
  WORKDIR="$(make_repo t13)"
  # Create one commit WITHOUT marker (plumbing)
  (cd "$WORKDIR" && echo "x" >> a.txt)
  local sha
  sha="$(fixture_commit "$WORKDIR" "no marker here")"
  set +e
  (cd "$WORKDIR" && printf 'refs/heads/feature/x %s refs/heads/feature/x 0000000000000000000000000000000000000000\n' "$sha" \
    | "$MARKER" origin https://example.com >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 16 ]]; then
    pass "T13: pre-push marker sentinel rejects commit without marker (rc=16)"
  else
    fail "T13: expected rc=16; got rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 14: Pre-push marker sentinel REJECTS a hand-typed AIAD-Gate trailer
#
# 🇨🇿 Tenhle test dřív tvrdil opak — že sentinel commit s trailerem PŘIJME
# (rc=0) — a fixture k němu používá `AIAD-Gate: passed/0xfeed`, tedy vymyšlenou
# sha. Test tím pádem kodifikoval zranitelnost jako správné chování: kdokoli si
# autorizoval jakýkoli commit napsáním jednoho řádku, a suite to hlídala, aby to
# tak zůstalo. Kdyby se hook opravil bez otočení tohohle tvrzení, sada by
# zčervenala a oprava by vypadala jako regrese — a někdo by ji „opravil"
# revertem.
#
# Trailer je metadata (MASTER gate contract, GC-1). Autorizace stojí na ledgeru,
# který zapisuje sama brána.
# ---------------------------------------------------------------------------

t14() {
  WORKDIR="$(make_repo t14)"
  (cd "$WORKDIR" && echo "y" >> a.txt)
  local sha
  sha="$(fixture_commit "$WORKDIR" "feat: thing

AIAD-Gate: passed/0xfeed")"
  set +e
  (cd "$WORKDIR" && printf 'refs/heads/feature/x %s refs/heads/feature/x 0000000000000000000000000000000000000000\n' "$sha" \
    | "$MARKER" origin https://example.com >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -ne 0 ]]; then
    pass "T14: pre-push marker sentinel REJECTS a hand-typed AIAD-Gate trailer (rc=$rc)"
  else
    fail "T14: a hand-typed 'AIAD-Gate: passed/0xfeed' still authorized the push (rc=0)"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 15: Static scanner detects forbidden phrases in seeded file
# ---------------------------------------------------------------------------

t15() {
  WORKDIR="$(mktemp -d -t aiad-scan.XXXXXX)"
  pushd "$WORKDIR" >/dev/null
  /usr/bin/git init -q -b main
  mkdir -p docs/ai-review
  echo 'Use override mechanism if you have valid justification' > docs/bad.md
  cp "$REPO_ROOT/docs/ai-review/ENFORCEMENT_CONTRACT.md" docs/ai-review/ENFORCEMENT_CONTRACT.md
  # The scanner uses git rev-parse to find PROJECT_ROOT; point it here.
  set +e
  "$SCANNER" >/dev/null 2>&1
  local rc=$?
  set -e
  popd >/dev/null
  if [[ "$rc" -eq 1 ]]; then
    pass "T15: scanner detects forbidden phrase in seeded file (rc=1)"
  else
    fail "T15: scanner did not flag seeded forbidden phrase; rc=$rc"
  fi
  rm -rf "$WORKDIR"; WORKDIR=""
}

# ---------------------------------------------------------------------------
# Test 16: No hook contains forbidden phrases in the live repo
# ---------------------------------------------------------------------------

t16() {
  # Run scanner against the live repo
  set +e
  (cd "$REPO_ROOT" && "$SCANNER" >/dev/null 2>&1)
  local rc=$?
  set -e
  if [[ "$rc" -eq 0 ]]; then
    pass "T16: live repo has no forbidden phrases (scanner passes)"
  else
    fail "T16: live repo scanner reports violations — see scripts/check-aiad-enforcement.sh output"
  fi
}

# ---------------------------------------------------------------------------
# Test 17: post-commit-ai-review does not contain primary-enforcement wording
# ---------------------------------------------------------------------------

t17() {
  local f="$REPO_ROOT/.githooks/post-commit-ai-review"
  if [[ ! -f "$f" ]]; then
    fail "T17: post-commit-ai-review not found"
    return
  fi
  if grep -qE 'commit is already created|git commit --amend|follow-up commit to address' "$f"; then
    fail "T17: post-commit-ai-review still contains forbidden remediation wording"
  else
    pass "T17: post-commit-ai-review free of primary-enforcement wording"
  fi
}

# ---------------------------------------------------------------------------
# Test 18: pre-push-ai-review no longer offers legacy bypass advice
# ---------------------------------------------------------------------------

t18() {
  local f="$REPO_ROOT/.githooks/pre-push-ai-review"
  if [[ ! -f "$f" ]]; then
    fail "T18: pre-push-ai-review missing"
    return
  fi
  if grep -qE 'AI_REVIEW_BYPASS=1 git push|EMERGENCY_PUSH=1 git push' "$f"; then
    fail "T18: pre-push-ai-review still advertises legacy bypass env vars"
  else
    pass "T18: pre-push-ai-review no longer advertises legacy bypass env vars"
  fi
}

# ---------------------------------------------------------------------------
# Runner
# ---------------------------------------------------------------------------

printf '%s═══ AIAD Commit Gate test suite ═══%s\n' "$YELLOW" "$NC"

t1; t2; t3; t4; t5; t6
t7; t8; t9; t10; t11; t12
t13; t14
t15; t16
t17; t18

printf '\n%sResults:%s %d passed, %d failed\n' "$YELLOW" "$NC" "$passed" "$failed"
if (( failed > 0 )); then
  printf '%sFailures:%s\n' "$RED" "$NC"
  for f in "${fail_log[@]}"; do
    printf '  - %s\n' "$f"
  done
  exit 1
fi
exit 0
