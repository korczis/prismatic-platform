#!/usr/bin/env bash
# doctrine-mission command integration consistency check
#
# The `/doctrine-mission` command is assembled from 4 independently-authored
# files with no compiler, mix task, or type system tying them together:
#
#   1. .claude/skills/doctrine-mission/SKILL.md
#      (skill definition — dispatch entry point)
#   2. .aiad/commands/doctrine-mission.md
#      (command spec — YAML frontmatter `command-spec:` block, id: "doctrine-mission")
#   3. .aiad/workflows/doctrine-mission.workflow.md
#      (workflow — execution stages)
#   4. .aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md
#      (underlying prompt template dispatched by the workflow)
#
# Without an explicit check, any one of these can silently drift out of sync:
# a renamed/moved file, a corrupted or missing command-spec id, a workflow
# that stops referencing the prompt, a CLAUDE.md entry that falls out of date,
# or — worst case — the STORED prompt template getting filled in with one
# task's specific answers and committed that way, poisoning it for every
# future `/doctrine-mission` invocation (it must stay generic/reusable).
#
# This script is the enforcement layer that turns "4 static files" into a
# checked, mutually-consistent integration.
#
# Checks performed:
#   1. SKILL.md exists and is non-empty
#   2. Command spec exists, is non-empty, and contains a `command-spec:` YAML
#      block with `id: "doctrine-mission"`
#   3. Workflow file exists and is non-empty
#   4. Prompt template exists, is non-empty, and STILL contains all 4 literal
#      placeholder markers (confirms the stored template has not been
#      accidentally filled in / corrupted with one task's answers)
#   5. Command spec references the prompt file's path (cross-reference)
#   6. Root CLAUDE.md has a "Functional layer" line mentioning all 4 paths
#      together (cross-reference)
#
# Usage:
#   scripts/validate-doctrine-mission-integration.sh           # check (default)
#   scripts/validate-doctrine-mission-integration.sh --report  # verbose per-check dump
#
# Exit 0 = all checks pass. Exit 1 = one or more checks failed (itemized).

set -uo pipefail

# Anchor to project root regardless of CWD (mix cmd umbrella context fix,
# matches scripts/validate-zero-bare-rescue.sh / validate-promo-broken-refs.sh).
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT"
fi

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

MODE="${1:-check}"

SKILL_FILE=".claude/skills/doctrine-mission/SKILL.md"
SKILL_DIR=".claude/skills/doctrine-mission/"
COMMAND_SPEC_FILE=".aiad/commands/doctrine-mission.md"
WORKFLOW_FILE=".aiad/workflows/doctrine-mission.workflow.md"
PROMPT_FILE=".aiad/prompts/full-repo-doctrine-enforcement-mission.prompt.md"
CLAUDE_MD="CLAUDE.md"

# Literal placeholder markers that MUST remain in the stored prompt template.
# If any of these is missing, the template has been filled in with a
# concrete task's answers and committed that way — it is no longer reusable.
PLACEHOLDER_MARKERS=(
  '[INSERT THE ACTUAL IMPLEMENTATION TASK HERE]'
  '[INSERT REQUIRED FEATURES, BUGS, FILES, ROUTES, CONTRACTS, OR ACCEPTANCE CRITERIA HERE]'
  '[INSERT TRUE OUT-OF-SCOPE ITEMS HERE, OR WRITE "NONE"]'
  '[INSERT DEPLOYMENT, COMPATIBILITY, DATA, SECURITY, OR DEADLINE CONSTRAINTS HERE]'
)

FAILURES=()
CHECKS_RUN=0
CHECKS_PASSED=0

pass() {
  CHECKS_PASSED=$((CHECKS_PASSED + 1))
  echo -e "  ${GREEN}[PASS]${NC} $1"
}

fail() {
  FAILURES+=("$1")
  echo -e "  ${RED}[FAIL]${NC} $1"
}

check() {
  CHECKS_RUN=$((CHECKS_RUN + 1))
}

echo -e "${CYAN}doctrine-mission integration consistency check${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# --- Check 1: SKILL.md exists and is non-empty ------------------------------
check
if [[ ! -f "$SKILL_FILE" ]]; then
  fail "SKILL.md missing ($SKILL_FILE)"
elif [[ ! -s "$SKILL_FILE" ]]; then
  fail "SKILL.md is empty ($SKILL_FILE)"
else
  pass "SKILL.md exists and is non-empty ($SKILL_FILE)"
fi

# --- Check 2: command spec exists, non-empty, has command-spec: id --------
check
if [[ ! -f "$COMMAND_SPEC_FILE" ]]; then
  fail "command spec missing ($COMMAND_SPEC_FILE)"
elif [[ ! -s "$COMMAND_SPEC_FILE" ]]; then
  fail "command spec is empty ($COMMAND_SPEC_FILE)"
elif ! grep -q '^command-spec:[[:space:]]*$' "$COMMAND_SPEC_FILE"; then
  fail "command spec missing 'command-spec:' YAML block ($COMMAND_SPEC_FILE)"
elif ! grep -qE '^[[:space:]]*id:[[:space:]]*"doctrine-mission"[[:space:]]*$' "$COMMAND_SPEC_FILE"; then
  fail "command spec missing 'id: \"doctrine-mission\"' under command-spec: ($COMMAND_SPEC_FILE)"
else
  pass "command spec exists, non-empty, has command-spec: id: \"doctrine-mission\" ($COMMAND_SPEC_FILE)"
fi

# --- Check 3: workflow file exists and is non-empty -------------------------
check
if [[ ! -f "$WORKFLOW_FILE" ]]; then
  fail "workflow missing ($WORKFLOW_FILE)"
elif [[ ! -s "$WORKFLOW_FILE" ]]; then
  fail "workflow is empty ($WORKFLOW_FILE)"
else
  pass "workflow exists and is non-empty ($WORKFLOW_FILE)"
fi

# --- Check 4: prompt template exists, non-empty, still generic -------------
check
if [[ ! -f "$PROMPT_FILE" ]]; then
  fail "prompt template missing ($PROMPT_FILE)"
elif [[ ! -s "$PROMPT_FILE" ]]; then
  fail "prompt template is empty ($PROMPT_FILE)"
else
  MISSING_MARKERS=()
  for marker in "${PLACEHOLDER_MARKERS[@]}"; do
    if ! grep -qF "$marker" "$PROMPT_FILE"; then
      MISSING_MARKERS+=("$marker")
    fi
  done
  if [[ ${#MISSING_MARKERS[@]} -gt 0 ]]; then
    fail "prompt template no longer generic — missing placeholder marker(s) (has it been filled in and committed by mistake?): ($PROMPT_FILE)"
    for marker in "${MISSING_MARKERS[@]}"; do
      echo -e "         ${YELLOW}missing:${NC} $marker"
    done
  else
    pass "prompt template exists, non-empty, and all 4 placeholder markers intact ($PROMPT_FILE)"
  fi
fi

# --- Check 5: command spec cross-references the prompt file path ----------
check
if [[ -f "$COMMAND_SPEC_FILE" ]] && grep -qF "$PROMPT_FILE" "$COMMAND_SPEC_FILE"; then
  pass "command spec references prompt file path ($PROMPT_FILE)"
else
  fail "command spec does not reference prompt file path ($PROMPT_FILE) — cross-reference missing in $COMMAND_SPEC_FILE"
fi

# --- Check 6: CLAUDE.md has a "Functional layer" line with all 4 paths ----
check
if [[ ! -f "$CLAUDE_MD" ]]; then
  fail "root CLAUDE.md missing ($CLAUDE_MD)"
else
  # "Functional layer:" lines may wrap across 2+ physical lines (see the
  # route-align precedent at ~line 290), and CLAUDE.md may contain more than
  # one such line (one per functional-layer-documented command). Collect each
  # "Functional layer:" line together with the following line, joined into a
  # single string per occurrence, then check whether ANY occurrence mentions
  # all 4 doctrine-mission paths together.
  # Note: the established "Functional layer:" convention (see the route-align
  # entry) references the skill DIRECTORY, not the SKILL.md filename itself —
  # match SKILL_DIR here, not SKILL_FILE.
  FOUND_XREF=0
  while IFS= read -r block; do
    if grep -qF "$SKILL_DIR" <<<"$block" \
      && grep -qF "$COMMAND_SPEC_FILE" <<<"$block" \
      && grep -qF "$WORKFLOW_FILE" <<<"$block" \
      && grep -qF "$PROMPT_FILE" <<<"$block"; then
      FOUND_XREF=1
      break
    fi
  done < <(grep -A1 "Functional layer:" "$CLAUDE_MD" | awk 'BEGIN{RS="--\n"} {gsub(/\n/," "); print}')

  if [[ "$FOUND_XREF" -eq 1 ]]; then
    pass "CLAUDE.md 'Functional layer' line references all 4 doctrine-mission paths together"
  else
    fail "CLAUDE.md has no 'Functional layer' line mentioning all 4 doctrine-mission paths together ($SKILL_DIR, $COMMAND_SPEC_FILE, $WORKFLOW_FILE, $PROMPT_FILE)"
  fi
fi

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

case "$MODE" in
  --report)
    echo "Checks run:    $CHECKS_RUN"
    echo "Checks passed: $CHECKS_PASSED"
    echo "Checks failed: ${#FAILURES[@]}"
    ;;
esac

if [[ ${#FAILURES[@]} -gt 0 ]]; then
  echo ""
  echo -e "${RED}doctrine-mission integration check FAILED — ${#FAILURES[@]}/${CHECKS_RUN} check(s) failed${NC}"
  echo ""
  echo "Failed checks:"
  for f in "${FAILURES[@]}"; do
    echo -e "  ${RED}-${NC} $f"
  done
  echo ""
  echo "Fix options:"
  echo "  1. Create/restore the missing file(s) listed above."
  echo "  2. Ensure .aiad/commands/doctrine-mission.md has a command-spec: block"
  echo "     with id: \"doctrine-mission\" and references the prompt file path."
  echo "  3. Never commit the prompt template with its placeholders filled in —"
  echo "     fill them in a copy/temporary dispatch, not the stored template."
  echo "  4. Ensure CLAUDE.md's 'Functional layer' line for /doctrine-mission"
  echo "     lists all 4 paths together."
  exit 1
else
  echo ""
  echo -e "${GREEN}[OK]${NC} doctrine-mission integration check PASSED — $CHECKS_PASSED/$CHECKS_RUN checks passed"
  exit 0
fi
