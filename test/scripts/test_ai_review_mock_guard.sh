#!/usr/bin/env bash
#
# Regression test: the deterministic mock reviewer must not be able to authorize
# a commit.
#
# 🇨🇿 Proč tento test existuje:
#   `AI_REVIEW_PROVIDER=mock` vyrábí verdikt bez recenzenta. Ve výchozím režimu
#   (`AI_REVIEW_MOCK_RESULT=pass`) je tím verdiktem
#   `{"decision":{"allow_merge":true}}` a `scripts/ai_review.sh` skončí kódem 0 —
#   což kanonická commit brána zapíše do auditní knihy jako pravý `gate_passed`
#   záznam. Jedinou "ochranou" byl komentář "for deterministic testing", takže
#   `AI_REVIEW_PROVIDER=mock git commit` byl kompletní obchvat autorizace
#   dostupný komukoli, a to se stopou v auditu k nerozeznání od skutečné recenze.
#
#   Mock ale nelze zrušit: regresní sady na něm deterministicky a bez sítě ženou
#   retry, timeout, transport-failure i schema cesty. Rozdíl mezi testem a
#   commitem nedělá proměnná, kterou testy nastavují — dělá ho INDEX, který se
#   recenzuje. Skutečný `git commit` recenzuje index, ze kterého git commit
#   vyrobí; testy staví jednorázový index přes `mktemp` + `read-tree`, právě aby
#   se nedotkly reálného indexu vývojáře.
#
# The invariants this test enforces:
#   1. With that test context present, the mock still works — otherwise this
#      guard breaks the suites it exists to preserve.
#   2. Without it — staged mode against the index git commits from — the mock
#      never yields allow_merge:true. It fails loudly, names AI_REVIEW_PROVIDER,
#      and exits non-zero.
#   3. The refusal never falls through to a real reviewer: no `claude` process,
#      no network call.
#   4. MUTATION: with the guard deleted from a temp copy of the script, the
#      bypass comes straight back. That row is what proves the guard, and not
#      some incidental property of the harness, is doing the work.

# Hooks in this repository leak GIT_DIR into their children, which overrides
# repository discovery for every git call this test makes — including the ones
# that decide which index is under review. Clear the whole family first.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

AI_REVIEW="$PROJECT_ROOT/scripts/ai_review.sh"
PARSER="$PROJECT_ROOT/scripts/ai_review_parser.sh"
PROMPT_FILE="$PROJECT_ROOT/.claude/prompts/codex_review.md"

failures=0
checks=0

pass() { checks=$((checks + 1)); printf '  ✅ %s\n' "$1"; }

fail() {
  checks=$((checks + 1))
  failures=$((failures + 1))
  printf '  ❌ %s\n' "$1" >&2
}

printf '\n== AI review mock-provider containment ==\n'

for required in "$AI_REVIEW" "$PARSER"; do
  [[ -x "$required" ]] || {
    printf '  ❌ missing or non-executable: %s\n' "${required#"$PROJECT_ROOT"/}" >&2
    exit 1
  }
done

[[ -f "$PROMPT_FILE" ]] || {
  printf '  ❌ review prompt file missing: %s\n' "${PROMPT_FILE#"$PROJECT_ROOT"/}" >&2
  exit 1
}

SANDBOX="$(mktemp -d)"
REAL_GIT_DIR="$(cd "$PROJECT_ROOT" && git rev-parse --absolute-git-dir 2>/dev/null || true)"
GIT_DIR_INDEX=""

cleanup() {
  [[ -n "$GIT_DIR_INDEX" ]] && rm -f "$GIT_DIR_INDEX"
  rm -rf "$SANDBOX"
}
trap cleanup EXIT

# ---------------------------------------------------------------------------
# Hermetic reviewer: a shim that records any attempt to reach the real CLI or
# the network, so "no fallthrough" is asserted rather than assumed.
# ---------------------------------------------------------------------------
SHIM_BIN="$SANDBOX/bin"
REVIEWER_TOUCHED="$SANDBOX/reviewer_was_called"
mkdir -p "$SHIM_BIN"

for shimmed in claude curl; do
  cat > "$SHIM_BIN/$shimmed" <<SHIM
#!/usr/bin/env bash
printf '%s %s\n' "$shimmed" "\$*" >> "$REVIEWER_TOUCHED"
echo "FATAL: the test reached the real reviewer via $shimmed" >&2
exit 97
SHIM
  chmod +x "$SHIM_BIN/$shimmed"
done

# ---------------------------------------------------------------------------
# A throwaway index: an addition on top of HEAD, built without writing a single
# object and without touching the developer's real index. This is the same shape
# the existing suites use (seed_throwaway_index / run_staged_probe), which is
# exactly why the guard keys on it.
# ---------------------------------------------------------------------------
seed_throwaway_index() {
  local target="$1"
  local blob

  blob="$(cd "$PROJECT_ROOT" && git rev-parse "HEAD:CLAUDE.md" 2>/dev/null)" || return 1
  [[ -n "$blob" ]] || return 1

  GIT_INDEX_FILE="$target" git -C "$PROJECT_ROOT" read-tree HEAD 2>/dev/null || return 1
  GIT_INDEX_FILE="$target" git -C "$PROJECT_ROOT" update-index --add \
    --cacheinfo "100644,$blob,test/scripts/.mock_guard_probe_$$" 2>/dev/null || return 1
}

fixture_commit() {
  cd "$PROJECT_ROOT" && git rev-list --no-merges -n 1 HEAD 2>/dev/null
}

# usage: run_review <case-name> <script> [VAR=value ...] -- <args...>
#
# Runs in a subshell so ANTHROPIC_API_KEY can be dropped unconditionally: every
# case here must be hermetic. The shim PATH is prepended, never replaced — the
# script still needs git, jq and coreutils.
run_review() {
  local name="$1"; shift
  local script="$1"; shift
  local dir="$SANDBOX/$name"
  mkdir -p "$dir"

  (
    unset ANTHROPIC_API_KEY
    export PATH="$SHIM_BIN:$PATH"
    export AI_REVIEW_PROMPT_FILE="$PROMPT_FILE"
    export AI_REVIEW_CACHE_DIR="$dir/cache"
    export AI_REVIEW_MAX_ATTEMPTS=1
    cd "$PROJECT_ROOT" || exit 99

    while [[ "${1:-}" != "--" && $# -gt 0 ]]; do
      export "${1?}"
      shift
    done
    shift || true

    bash "$script" "$@"
  ) >"$dir/out.txt" 2>&1

  printf '%s' "$?"
}

out_of() { cat "$SANDBOX/$1/out.txt" 2>/dev/null; }

# Did this run produce a merge authorization? Two independent readings: the
# human verdict line the gate's operator sees, and the machine verdict the gate
# actually acts on. Either one alone can be right by accident.
granted_merge() {
  local name="$1"
  local verdict="$SANDBOX/$name/cache/last_review.json"

  grep -q 'PASS: Review passed' "$SANDBOX/$name/out.txt" 2>/dev/null && return 0
  [[ -f "$verdict" ]] && jq -e '.decision.allow_merge == true' "$verdict" >/dev/null 2>&1 && return 0
  return 1
}

# Non-vacuity: the verdict came from the mock reviewer, not from one of the
# short-circuits above it. `perform_review` answers PASS for an empty diff
# without ever calling a reviewer, and that PASS looks identical from the
# outside — a mutation row asserting only "it passed" would be satisfied by an
# empty index and would prove nothing.
mock_verdict_used() {
  local verdict="$SANDBOX/$1/cache/last_review.json"

  [[ -f "$verdict" ]] || return 1
  jq -e '.summary | test("^Mock review")' "$verdict" >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# 1. The guard's test context is present → the mock still works.
#    If these fail, the existing regression suites are broken by this change.
# ---------------------------------------------------------------------------
printf '\n-- mock remains usable where the suites use it --\n'

FIXTURE="$(fixture_commit)"

if [[ -z "$FIXTURE" ]]; then
  fail "no non-merge commit available as a review fixture (test environment problem)"
else
  rc="$(run_review commit_pass "$AI_REVIEW" \
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --commit "$FIXTURE")"
  if [[ "$rc" == "0" ]] && granted_merge commit_pass && mock_verdict_used commit_pass; then
    pass "mock PASS on a commit-ish still exits 0 (suites + just ai-review-mock-pass)"
  else
    fail "mock PASS on a commit-ish should exit 0 with a PASS verdict, got rc=$rc"
  fi

  rc="$(run_review commit_fail "$AI_REVIEW" \
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=fail -- --commit "$FIXTURE")"
  if [[ "$rc" == "1" ]]; then
    pass "mock FAIL on a commit-ish still exits 1 (blocking verdict, not a config error)"
  else
    fail "mock FAIL on a commit-ish should exit 1, got $rc"
  fi
fi

THROWAWAY_INDEX="$SANDBOX/throwaway.index"
if ! seed_throwaway_index "$THROWAWAY_INDEX"; then
  fail "could not seed a throwaway index (test environment problem)"
else
  rc="$(run_review staged_throwaway "$AI_REVIEW" \
    "GIT_INDEX_FILE=$THROWAWAY_INDEX" \
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --staged)"
  if [[ "$rc" == "0" ]] && granted_merge staged_throwaway && mock_verdict_used staged_throwaway; then
    pass "mock PASS in --staged mode against a throwaway index still exits 0"
  else
    fail "mock --staged against a throwaway index should still exit 0, got rc=$rc"
  fi
fi

# Seeded here because two sections need it: the `git commit -a` refusal below,
# and the mutation experiment, which must run against an index that carries a
# real diff so a returning bypass cannot be confused with an empty-tree PASS.
if [[ -n "$REAL_GIT_DIR" ]] && seed_throwaway_index "$REAL_GIT_DIR/next-index-mock-guard-$$"; then
  GIT_DIR_INDEX="$REAL_GIT_DIR/next-index-mock-guard-$$"
fi

# ---------------------------------------------------------------------------
# 2. Without that context — the index a commit is actually made from — the mock
#    must not produce an authorization.
# ---------------------------------------------------------------------------
printf '\n-- mock cannot authorize the index under commit --\n'

rc="$(run_review staged_real "$AI_REVIEW" \
  AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --staged)"

if granted_merge staged_real; then
  fail "AI_REVIEW_PROVIDER=mock still granted allow_merge for the real index — bypass is live"
else
  pass "AI_REVIEW_PROVIDER=mock yields no allow_merge verdict for the real index"
fi

if [[ "$rc" != "0" ]]; then
  pass "refusal exits non-zero (rc=$rc, fail closed)"
else
  fail "refusal exited 0 — the gate would record this as a pass"
fi

if out_of staged_real | grep -q 'AI_REVIEW_PROVIDER'; then
  pass "refusal names AI_REVIEW_PROVIDER, so the operator knows what to remove"
else
  fail "refusal does not name AI_REVIEW_PROVIDER — a silent block is a debugging trap"
fi

if out_of staged_real | grep -qi 'REFUSED'; then
  pass "refusal is explicit, not an incidental error"
else
  fail "refusal carries no explicit message"
fi

# The `git commit -a` / partial-commit shape: git hands the hook one of its own
# temporary indexes inside $GIT_DIR. Pointing at a file there must be refused
# just like the default index, or the guard only covers plain `git commit`.
if [[ -z "$GIT_DIR_INDEX" ]]; then
  fail "could not seed an index inside the git directory (test environment problem)"
else
  rc="$(run_review staged_gitdir_index "$AI_REVIEW" \
    "GIT_INDEX_FILE=$GIT_DIR_INDEX" \
    AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --staged)"

  if [[ "$rc" != "0" ]] && ! granted_merge staged_gitdir_index; then
    pass "a git-owned temporary index (git commit -a shape) is refused too"
  else
    fail "mock authorized a GIT_INDEX_FILE inside \$GIT_DIR — 'git commit -a' still bypasses"
  fi
fi

# 3. No fallthrough: refusing must not quietly hand the diff to a real reviewer.
if [[ -f "$REVIEWER_TOUCHED" ]]; then
  fail "a real reviewer was invoked: $(tr '\n' ';' < "$REVIEWER_TOUCHED")"
else
  pass "no run reached the real claude CLI or the network"
fi

# ---------------------------------------------------------------------------
# 4. MUTATION. Everything above can pass for reasons that have nothing to do
#    with the guard — a broken sandbox, an empty index, a script that errors out
#    early. Delete the guard from a copy and the bypass must come back; if it
#    does not, the guard is not what is holding the line.
# ---------------------------------------------------------------------------
printf '\n-- mutation: remove the guard, the bypass must return --\n'

MUT_DIR="$SANDBOX/mutant"
mkdir -p "$MUT_DIR"
CONTROL_COPY="$MUT_DIR/ai_review_control.sh"
MUTANT_COPY="$MUT_DIR/ai_review_mutant.sh"

cp "$AI_REVIEW" "$CONTROL_COPY"
# The script resolves its parser relative to its own location.
ln -sf "$PARSER" "$MUT_DIR/$(basename "$PARSER")"

# Excise the enforcement block: from the call itself down to the `fi` that
# closes it. Anchored on the call, not on the message, so a reworded refusal
# does not silently turn this mutation into a no-op.
sed '/mock_provider_is_forbidden "\$commit_hash"; then/,/^    fi$/d' "$CONTROL_COPY" > "$MUTANT_COPY"
chmod +x "$CONTROL_COPY" "$MUTANT_COPY"

if cmp -s "$CONTROL_COPY" "$MUTANT_COPY"; then
  fail "mutation removed nothing — the guard's call site was not found in the script"
elif grep -q 'mock_provider_is_forbidden "\$commit_hash"' "$MUTANT_COPY"; then
  fail "mutation left the enforcement call in place"
elif ! bash -n "$MUTANT_COPY" 2>/dev/null; then
  fail "mutant does not parse — the excision cut too much to be a valid experiment"
else
  pass "mutant differs from control and still parses"

  # Both arms run against the same git-owned index — the shape `git commit -a`
  # hands the hook — so the only difference between them is the guard.
  if [[ -z "$GIT_DIR_INDEX" ]]; then
    fail "no git-owned index to mutate against (test environment problem)"
  else
    # Control: the copied script, unmutated, in the same sandbox. Proves the
    # mutant's result comes from the missing guard and not from being a copy.
    rc="$(run_review mutation_control "$CONTROL_COPY" \
      "GIT_INDEX_FILE=$GIT_DIR_INDEX" \
      AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --staged)"
    if [[ "$rc" != "0" ]] && ! granted_merge mutation_control; then
      pass "control copy (guard intact) refuses the index under commit"
    else
      fail "control copy did not refuse — the sandbox, not the guard, is deciding the outcome"
    fi

    rc="$(run_review mutation_mutant "$MUTANT_COPY" \
      "GIT_INDEX_FILE=$GIT_DIR_INDEX" \
      AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass -- --staged)"
    if [[ "$rc" == "0" ]] && granted_merge mutation_mutant && mock_verdict_used mutation_mutant; then
      pass "guard removed → AI_REVIEW_PROVIDER=mock authorizes the index under commit again (guard is load-bearing)"
    else
      fail "guard removed but the bypass did not return (rc=$rc) — this test proves nothing about the guard"
    fi
  fi
fi

printf '\n'

if [[ "$failures" -gt 0 ]]; then
  printf '❌ AI review mock containment: %d of %d check(s) failed\n\n' "$failures" "$checks"
  exit 1
fi

printf '✅ AI review mock containment intact: %d/%d checks passed\n\n' "$checks" "$checks"
