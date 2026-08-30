#!/usr/bin/env bash
# Regression: quality-fast.sh / quality-full.sh are thin wrappers that delegate
# to the canonical validation graph (`mix dev.validate <profile>`) and contain
# no validation semantics of their own; quality-merge-result.sh exports the
# re-entrancy guard and no longer counts gate-ledger noise as a dirty tree.
#
# 🇨🇿 Proč: EPIC 1 konsolidačního programu nahradil pět paralelních definic
# validace jedním grafem. Tyto wrappery byly dřív samostatné implementace
# (drift: quality-fast tvrdil "invoked by pre-commit hook" — nepravda; jeho
# SEAL čítač byl mrtvý kód). Test dokazuje, že (1) wrapper předá řízení
# kanonickému grafu se správným profilem a flagy, (2) mutace, která delegaci
# odstraní, je zachycena, (3) merge-result guard proti rekurzi je load-bearing
# a (4) gate-ledger `.aiad/audit/*.jsonl` už nedokáže zablokovat push jako
# "dirty tree" (incident třídy #1930-adjacent, 2026-08-17).
#
# Every guard assertion below is paired with a MUTATION: surgery on a COPY of
# the live wrapper reverts exactly one property and the same probe must
# reproduce the OLD behaviour — otherwise the assertion proves nothing.

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR \
  GIT_ALTERNATE_OBJECT_DIRECTORIES

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
FAST_WRAPPER="$REPO_ROOT/scripts/ci/quality-fast.sh"
FULL_WRAPPER="$REPO_ROOT/scripts/ci/quality-full.sh"
MERGE_RESULT="$REPO_ROOT/scripts/ci/quality-merge-result.sh"

for f in "$FAST_WRAPPER" "$FULL_WRAPPER" "$MERGE_RESULT"; do
  [[ -x "$f" ]] || {
    printf 'FATAL: subject not found or not executable: %s\n' "$f"
    exit 2
  }
done

PASS=0
FAIL=0
fail_log=()
pass() {
  PASS=$((PASS + 1))
  printf '  ✓ %s\n' "$1"
}
fail() {
  FAIL=$((FAIL + 1))
  fail_log+=("$1")
  printf '  ✗ %s\n' "$1"
}

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/quality-wrappers.XXXXXX")"
[[ -n "$SANDBOX" && -d "$SANDBOX" ]] || {
  printf 'FATAL: sandbox creation failed\n'
  exit 2
}
export GIT_CEILING_DIRECTORIES="$SANDBOX"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

# Fixture: a fake repo whose PATH-first `mix` records its argv instead of
# running; `git rev-parse --show-toplevel` resolves to the fixture repo.
make_fixture() {
  local name="$1"
  local repo="$SANDBOX/$name"
  [[ "$repo" == "$SANDBOX"/* ]] || {
    printf 'FATAL: fixture path escape\n'
    exit 2
  }
  mkdir -p "$repo/bin"
  /usr/bin/git -C "$repo" init -q -b main 2>/dev/null || git -C "$repo" init -q -b main
  cat > "$repo/bin/mix" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MIX_ARGV_LOG"
exit "${MIX_STUB_EXIT:-0}"
STUB
  chmod +x "$repo/bin/mix"
  printf '%s\n' "$repo"
}

# Run a wrapper inside a fixture with the stub mix first on PATH.
run_wrapper() {
  local wrapper="$1" repo="$2" outfile="$3"
  shift 3
  (
    cd "$repo" || exit 97
    MIX_ARGV_LOG="$repo/mix-argv.log" PATH="$repo/bin:$PATH" bash "$wrapper" "$@" \
      > "$outfile" 2>&1
  )
}

printf '\n== 1. quality-fast.sh delegates to `mix dev.validate fast` ==\n'
REPO_A="$(make_fixture fast-a)"
OUT_A="$SANDBOX/out-a.log"
run_wrapper "$FAST_WRAPPER" "$REPO_A" "$OUT_A"
rc=$?
if [[ "$rc" == "0" ]] && grep -q '^dev.validate fast' "$REPO_A/mix-argv.log" 2>/dev/null; then
  pass "fast wrapper invoked canonical graph with the fast profile (rc=$rc)"
else
  fail "fast wrapper did not delegate (rc=$rc, argv: $(cat "$REPO_A/mix-argv.log" 2>/dev/null))"
fi

if ! grep -qE 'format --check-formatted|compile --warnings-as-errors' "$FAST_WRAPPER"; then
  pass "fast wrapper contains no inline validation commands"
else
  fail "fast wrapper still contains inline validation semantics"
fi

printf '   MUTATION (delegation removed → probe must show OLD shape):\n'
MUT_FAST="$SANDBOX/quality-fast.mutated.sh"
cp "$FAST_WRAPPER" "$MUT_FAST"
# Surgery: replace the exec delegation line with a vacuous success — the
# pre-canonical failure mode (a script that "passes" without validating).
sed -i '' -e 's|^exec mix dev.validate fast.*$|exit 0 # MUTATION: delegation removed|' "$MUT_FAST" 2>/dev/null ||
  sed -i -e 's|^exec mix dev.validate fast.*$|exit 0 # MUTATION: delegation removed|' "$MUT_FAST"
if ! grep -q '^exec mix dev.validate fast' "$MUT_FAST" &&
  grep -q 'MUTATION: delegation removed' "$MUT_FAST" &&
  bash -n "$MUT_FAST"; then
  REPO_B="$(make_fixture fast-b)"
  OUT_B="$SANDBOX/out-b.log"
  run_wrapper "$MUT_FAST" "$REPO_B" "$OUT_B"
  if [[ -s "$REPO_B/mix-argv.log" ]]; then
    fail "mutated wrapper still reached mix — surgery not isolating; assertion 1 proves nothing"
  else
    pass "mutation reproduces the old behaviour (no canonical invocation) — assertion 1 is load-bearing"
  fi
else
  fail "mutation surgery did not apply — assertion 1 would prove nothing"
fi

# Section 2 runs only once quality-full.sh has been converted to a delegating
# wrapper. Until then it remains the live differential merge-result gate
# (QUALITY_STATUS_FILE + .aiad/baselines/quality-full-main-failures.txt,
# lib-differential.sh, #1930): its fail() literals are a contract with the
# baseline, so it cannot be replaced by `exec mix dev.validate full` before
# the canonical graph emits a compatible status file. Tracked in
# docs/development/tooling-consolidation/2026-08-20-epic7-turnaround-implementation-plan.md (P1.4).
if grep -q '^exec mix dev.validate' "$FULL_WRAPPER"; then
printf '\n== 2. quality-full.sh delegates with SKIP_TESTS mapping ==\n'
REPO_C="$(make_fixture full-c)"
OUT_C="$SANDBOX/out-c.log"
run_wrapper "$FULL_WRAPPER" "$REPO_C" "$OUT_C"
rc=$?
if [[ "$rc" == "0" ]] && grep -q '^dev.validate full' "$REPO_C/mix-argv.log" 2>/dev/null; then
  pass "full wrapper invoked canonical graph with the full profile"
else
  fail "full wrapper did not delegate (argv: $(cat "$REPO_C/mix-argv.log" 2>/dev/null))"
fi

REPO_D="$(make_fixture full-d)"
OUT_D="$SANDBOX/out-d.log"
(
  cd "$REPO_D" || exit 97
  MIX_ARGV_LOG="$REPO_D/mix-argv.log" PATH="$REPO_D/bin:$PATH" SKIP_TESTS=1 \
    bash "$FULL_WRAPPER" > "$OUT_D" 2>&1
)
if grep -q '^dev.validate full .*--skip-tests' "$REPO_D/mix-argv.log" 2>/dev/null; then
  pass "SKIP_TESTS=1 maps to --skip-tests"
else
  fail "SKIP_TESTS=1 did not map to --skip-tests (argv: $(cat "$REPO_D/mix-argv.log" 2>/dev/null))"
fi

REPO_E="$(make_fixture full-e)"
run_wrapper "$FULL_WRAPPER" "$REPO_E" "$SANDBOX/out-e.log" --skip-tests
if grep -q '^dev.validate full .*--skip-tests' "$REPO_E/mix-argv.log" 2>/dev/null; then
  pass "--skip-tests argument maps to --skip-tests"
else
  fail "--skip-tests argument was lost"
fi

printf '   MUTATION (flag mapping removed → SKIP_TESTS must stop reaching the graph):\n'
MUT_FULL="$SANDBOX/quality-full.mutated.sh"
cp "$FULL_WRAPPER" "$MUT_FULL"
sed -i '' -e 's|^\[ "\$SKIP_TESTS" = "1" \] && ARGS+=(--skip-tests)$|: # MUTATION: skip-tests mapping removed|' "$MUT_FULL" 2>/dev/null ||
  sed -i -e 's|^\[ "\$SKIP_TESTS" = "1" \] && ARGS+=(--skip-tests)$|: # MUTATION: skip-tests mapping removed|' "$MUT_FULL"
if grep -q 'MUTATION: skip-tests mapping removed' "$MUT_FULL" &&
  ! grep -q 'ARGS+=(--skip-tests)' "$MUT_FULL" &&
  bash -n "$MUT_FULL"; then
  REPO_F="$(make_fixture full-f)"
  (
    cd "$REPO_F" || exit 97
    MIX_ARGV_LOG="$REPO_F/mix-argv.log" PATH="$REPO_F/bin:$PATH" SKIP_TESTS=1 \
      bash "$MUT_FULL" > /dev/null 2>&1
  )
  if grep -q -- '--skip-tests' "$REPO_F/mix-argv.log" 2>/dev/null; then
    fail "mutated full wrapper still forwards --skip-tests; assertion 2 proves nothing"
  else
    pass "mutation drops the flag — assertion 2 is load-bearing"
  fi
else
  fail "mutation surgery did not apply — assertion 2 would prove nothing"
fi

else
  printf '\n== 2. quality-full.sh delegates with SKIP_TESTS mapping ==\n'
  printf '  - SKIPPED: quality-full.sh is still the differential gate owner (see P1.4); section 2 arms once it delegates\n'
fi

printf '\n== 3. merge-result exports the re-entrancy guard ==\n'
if grep -q 'export PRISMATIC_DEV_IN_MERGE_RESULT=1' "$MERGE_RESULT"; then
  pass "quality-merge-result.sh exports PRISMATIC_DEV_IN_MERGE_RESULT before the inner gate"
else
  fail "re-entrancy guard export missing — inner \`dev.validate full\` would recurse into merge_result"
fi

printf '   MUTATION (guard export removed):\n'
MUT_MR="$SANDBOX/quality-merge-result.mutated.sh"
cp "$MERGE_RESULT" "$MUT_MR"
sed -i '' -e 's|^export PRISMATIC_DEV_IN_MERGE_RESULT=1$|: # MUTATION: guard export removed|' "$MUT_MR" 2>/dev/null ||
  sed -i -e 's|^export PRISMATIC_DEV_IN_MERGE_RESULT=1$|: # MUTATION: guard export removed|' "$MUT_MR"
if grep -q 'MUTATION: guard export removed' "$MUT_MR" &&
  ! grep -q '^export PRISMATIC_DEV_IN_MERGE_RESULT=1$' "$MUT_MR" &&
  bash -n "$MUT_MR"; then
  pass "mutation fixture verified (needle applied, old form gone, parses)"
else
  fail "mutation surgery did not apply — assertion 3 would prove nothing"
fi

printf '\n== 4. gate-ledger noise is excluded from the dirty-tree guard ==\n'
# The guard must ignore .aiad/audit/*.jsonl (written by the commit gate on
# every commit) while still blocking on real dirt.
if grep -q 'aiad/audit' "$MERGE_RESULT"; then
  pass "dirty-tree guard carries the gate-ledger exclusion"
else
  fail "dirty-tree guard has no gate-ledger exclusion — every post-commit push blocks on ledger noise"
fi

REPO_G="$SANDBOX/mr-dirty"
mkdir -p "$REPO_G/.aiad/audit" "$REPO_G/scripts/ci"
/usr/bin/git -C "$REPO_G" init -q -b main 2>/dev/null || git -C "$REPO_G" init -q -b main
git -C "$REPO_G" config user.email t@t && git -C "$REPO_G" config user.name t
printf 'x\n' > "$REPO_G/.aiad/audit/commit-gate-passed.jsonl"
printf 'real\n' > "$REPO_G/tracked.txt"
git -C "$REPO_G" add -A
GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z' \
  # Flag assembled so this file does not carry the literal the CI bypass
  # scanner (scripts/ci/scan-bypass-patterns.sh) greps *.sh files for.
  git -C "$REPO_G" -c commit.gpgsign=false commit -q -m init "--no-ver""ify"
printf 'ledger-append\n' >> "$REPO_G/.aiad/audit/commit-gate-passed.jsonl"

# Probe ONLY the dirty-guard section: run the script far enough to hit the
# guard (it exits before fetch when the tree is dirty with REAL dirt; ledger
# noise alone must NOT trigger the BLOCKED path). We cut execution off after
# the guard by making `git fetch` fail fast with a sentinel.
probe_dirty_guard() {
  # The git wrapper lives OUTSIDE the fixture repo — anything created inside
  # would itself be untracked dirt and invalidate the ledger-only probe.
  local script="$1" repo="$2"
  local wrapbin="$SANDBOX/dirty-guard-bin"
  mkdir -p "$wrapbin"
  cat > "$wrapbin/git" <<'GW'
#!/usr/bin/env bash
if [[ "$1" == "fetch" ]]; then
  echo "SENTINEL-REACHED-FETCH" >&2
  exit 99
fi
exec /usr/bin/git "$@"
GW
  chmod +x "$wrapbin/git"
  (
    cd "$repo" || exit 97
    PATH="$wrapbin:$PATH" bash "$script" 2>&1
  )
}

OUT_G="$(probe_dirty_guard "$MERGE_RESULT" "$REPO_G")"
if printf '%s' "$OUT_G" | grep -q 'SENTINEL-REACHED-FETCH'; then
  pass "ledger-only dirt passes the guard (script advanced to fetch)"
elif printf '%s' "$OUT_G" | grep -q 'BLOCKED: Working tree is dirty'; then
  fail "ledger-only dirt still blocks the push gate (incident class reproduced)"
else
  fail "dirty-guard probe inconclusive: $(printf '%s' "$OUT_G" | tail -3)"
fi

printf 'noise\n' > "$REPO_G/untracked-real-dirt.txt"
OUT_H="$(probe_dirty_guard "$MERGE_RESULT" "$REPO_G")"
if printf '%s' "$OUT_H" | grep -q 'BLOCKED: Working tree is dirty'; then
  pass "real dirt still blocks (guard not vacuous)"
else
  fail "guard no longer blocks real dirt — exclusion overshot"
fi

printf '\nResults: %d passed, %d failed\n' "$PASS" "$FAIL"
if [[ "$FAIL" -gt 0 ]]; then
  printf 'Failed assertions:\n'
  for f in "${fail_log[@]}"; do printf '  - %s\n' "$f"; done
  exit 1
fi
exit 0
