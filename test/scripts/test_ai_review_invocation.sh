#!/usr/bin/env bash
#
# Regression test: the AI review call must be a bounded, tool-free completion,
# and a reviewer that cannot run must never report PASS.
#
# 🇨🇿 Proč tento test existuje:
#   `claude -p` NENÍ jedno dokončení — je to plná agentní session. Dokud se volání
#   v `scripts/ai_review.sh` nespouštělo s `--tools ""`, recenzent bral diff jen
#   jako výchozí bod a šel si ověřovat repozitář: měřený běh nad commitem
#   f871cad6f1 spotřeboval 13 tahů a 12 volání Bashe (sed/grep nad
#   `scripts/hooks/aiad-commit-gate.sh`) a trval 364 s. Rozpočet je 120 s, takže
#   `timeout` proces zabil na 121 s a push byl zablokován jako "config error".
#   Commity s dokumentací procházely za ~25 s, protože prozaický diff nevybízí
#   k ověřování — proto tentýž push část commitů zrecenzoval a na kódových se
#   zasekl. Nešlo o velikost diffu: největší diff v tom pushi (73 KB) prošel,
#   nejmenší selhání mělo 6 KB.
#
#   Druhá vada ve stejné rodině: bez `claude` v PATH a bez ANTHROPIC_API_KEY
#   skript vypsal "✅ PASS: Review passed with no issues" a skončil s kódem 0.
#   Stroj bez recenzenta tedy tiše propouštěl každý commit — přesný fail-open,
#   který contract §3 zakazuje.
#
# The invariants this test enforces:
#   1. The review call stays a pure function of the diff: no tools, no MCP
#      servers, bounded reasoning effort. A gate that reads worktree state
#      returns a verdict that depends on files the commit does not contain.
#   2. A reviewer that cannot run exits non-zero. "Could not review" is not
#      "reviewed and passed".
#   3. Setup/usage failures exit 3 (configuration error), not 1 (review FAIL) —
#      the gate must not blame the commit for the operator's missing jq.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

AI_REVIEW="$PROJECT_ROOT/scripts/ai_review.sh"
PROMPT_FILE="$PROJECT_ROOT/.claude/prompts/codex_review.md"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

printf '\n== AI review invocation contract ==\n'

[[ -x "$AI_REVIEW" ]] || {
  printf '  ❌ missing or non-executable: %s\n' "${AI_REVIEW#"$PROJECT_ROOT"/}" >&2
  exit 1
}

# ---------------------------------------------------------------------------
# 1. Structural: the CLI call must close the agentic loop.
# ---------------------------------------------------------------------------
# Isolate the `claude -p` invocation (it is line-continued across several lines)
# so a flag appearing in a comment elsewhere cannot satisfy these checks.
# The invocation is line-continued, so it is isolated before grepping: a flag
# appearing in a comment elsewhere in the file must not satisfy these checks.
# Anchored on `claude -p` rather than on the surrounding runner, so that
# replacing `timeout` with `run_with_deadline` (or anything later) does not
# silently stop locating the call and turn every check below into a skip.
# Anchored on a line that BEGINS with `claude -p` after optional whitespace, so
# comment lines discussing the flags cannot satisfy these checks. That is not a
# hypothetical: an earlier version of this locator matched anywhere in the line,
# so the explanatory comment above the invocation — which names --tools "",
# --strict-mcp-config and --effort — landed inside the range and every
# structural check passed against the prose. Removing the real flags still
# reported the contract intact.
invocation="$(sed -n '/^[[:space:]]*claude -p/,/|| cli_rc=\$?/p' "$AI_REVIEW")"

if [[ -z "$invocation" ]]; then
  fail "could not locate the 'timeout … claude -p' invocation in ai_review.sh"
else
  if grep -qE -- '--tools[[:space:]]+""' <<<"$invocation"; then
    pass "review call disables all tools (--tools \"\")"
  else
    fail "review call is missing --tools \"\" — claude -p will run an agentic loop and blow the ${AI_REVIEW_TIMEOUT:-120}s budget"
  fi

  if grep -qE -- '--strict-mcp-config' <<<"$invocation"; then
    pass "review call ignores ambient MCP servers (--strict-mcp-config)"
  else
    fail "review call is missing --strict-mcp-config — MCP startup cost and tool surface leak into the gate"
  fi

  if grep -qE -- '--effort[[:space:]]+(low|medium|high)' <<<"$invocation"; then
    pass "review call bounds reasoning effort (--effort)"
  else
    fail "review call does not bound --effort — reasoning tokens alone measured 126s on a code diff"
  fi
fi

# ---------------------------------------------------------------------------
# 2. Structural: no path may manufacture a PASS verdict for a missing provider.
# ---------------------------------------------------------------------------
if grep -qE '"summary":[[:space:]]*"Review skipped' "$AI_REVIEW"; then
  fail "ai_review.sh still synthesises a PASS verdict when no AI provider is available (fail-open)"
else
  pass "no synthesised PASS verdict for a missing provider"
fi

# ---------------------------------------------------------------------------
# Behavioural checks. All offline: they use the mock provider or no provider.
# ---------------------------------------------------------------------------
sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT

# A PATH containing everything ai_review.sh needs EXCEPT the claude CLI, so the
# no-provider branch is reached for real rather than simulated. Resolved with
# `type -P` so shell functions and aliases (this repo ships a git wrapper) cannot
# mask the real binary.
nocli_bin="$sandbox/bin"
mkdir -p "$nocli_bin"
missing_tool=""
for tool in bash git jq dirname basename date tee mkdir touch sed grep head wc rm stat cat timeout; do
  resolved="$(type -P "$tool" 2>/dev/null)"
  if [[ -z "$resolved" ]]; then
    missing_tool="$tool"
    break
  fi
  ln -sf "$resolved" "$nocli_bin/$tool"
done

# usage: run_review <cache-subdir> [VAR=value ...]
#
# Runs in a subshell rather than through `env` so that ANTHROPIC_API_KEY can be
# unset unconditionally: every case here must be hermetic, and none of them may
# reach the real API. Defaults are exported first and the caller's assignments
# after, so a case that deliberately points AI_REVIEW_PROMPT_FILE at a missing
# file overrides the default instead of being clobbered by it.
run_review() {
  local sub="$1"; shift
  local dir="$sandbox/$sub"
  mkdir -p "$dir"
  (
    unset ANTHROPIC_API_KEY
    export AI_REVIEW_PROMPT_FILE="$PROMPT_FILE" AI_REVIEW_CACHE_DIR="$dir"
    local assignment
    for assignment in "$@"; do
      export "${assignment?}"
    done
    bash "$AI_REVIEW" --commit HEAD
  ) >"$dir/out.txt" 2>&1
  printf '%s' "$?"
}

# 3. No provider at all must block, not pass.
if [[ -n "$missing_tool" ]]; then
  fail "cannot build a claude-free PATH: '$missing_tool' not found (test environment problem)"
elif [[ -n "$(type -P claude 2>/dev/null)" ]] && PATH="$nocli_bin" type -P claude >/dev/null 2>&1; then
  fail "sandbox PATH still exposes the claude CLI — the no-provider branch cannot be reached"
else
  rc="$(run_review noprovider "PATH=$nocli_bin")"
  if [[ "$rc" == "3" ]]; then
    pass "no CLI and no API key → exit 3 (configuration error), push blocked"
  else
    fail "no CLI and no API key should exit 3, got $rc"
  fi
  if grep -q 'PASS: Review passed' "$sandbox/noprovider/out.txt"; then
    fail "no-provider run still printed a PASS verdict (fail-open)"
  else
    pass "no-provider run prints no PASS verdict"
  fi
fi

# 4. Setup errors are configuration errors (3), not review verdicts (1).
rc="$(run_review noprompt AI_REVIEW_PROVIDER=mock AI_REVIEW_PROMPT_FILE=/nonexistent/prompt.md)"
if [[ "$rc" == "3" ]]; then
  pass "missing prompt file → exit 3, not a review FAIL"
else
  fail "missing prompt file should exit 3 (config error), got $rc"
fi

# 5. The normal verdict path is unchanged by the fail-closed work.
rc="$(run_review mockpass AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass)"
if [[ "$rc" == "0" ]]; then
  pass "mock PASS still exits 0"
else
  fail "mock PASS should exit 0, got $rc"
fi

rc="$(run_review mockfail AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=fail)"
if [[ "$rc" == "1" ]]; then
  pass "mock FAIL still exits 1 (blocking verdict, distinct from config error)"
else
  fail "mock FAIL should exit 1, got $rc"
fi

if [[ "$failures" -gt 0 ]]; then
  printf '\n❌ AI review invocation contract: %d check(s) failed\n\n' "$failures"
  exit 1
fi

printf '\n✅ AI review invocation contract intact\n\n'
