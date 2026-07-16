#!/usr/bin/env bash
#
# /scripts-mission integration validator
#
# Verifies the four artifacts that make up the `/scripts-mission` command
# stay mutually consistent:
#
#   1. .claude/skills/scripts-mission/SKILL.md               (skill definition)
#   2. .aiad/commands/scripts-mission.md                     (command spec)
#   3. .aiad/workflows/scripts-mission.workflow.md            (workflow)
#   4. .aiad/prompts/scripts-consolidation-mission.prompt.md  (prompt template)
#
# Mirrors the style/conventions of scripts/validate-nllb.sh and
# scripts/validate-promo-broken-refs.sh: log_* helpers, CHECKS/VIOLATIONS/
# WARNINGS counters, sectioned output, PROJECT_ROOT anchoring so the script
# behaves the same regardless of invoking CWD (mix cmd umbrella context).
#
# Hard checks (VIOLATIONS -> exit 1):
#   - SKILL.md exists and is non-empty
#   - command spec exists, is non-empty, and contains a `command-spec:` YAML
#     block with `id: "scripts-mission"`
#   - workflow file exists and is non-empty
#   - prompt file exists, is non-empty, and still contains its own defining
#     section headers (sanity check against truncation/corruption) --
#     "## 27. MIGRATION STRATEGY" and "## 39. FIRST ACTIONS"
#   - command spec cross-references the prompt file's path (grep check)
#
# Soft / informational check (WARNINGS -> does NOT fail the run):
#   - root CLAUDE.md mentions the functional-layer cross-reference for this
#     command (skill/spec/prompt/workflow paths). This line is intentionally
#     added by a separate coordinating session AFTER this validator's mission
#     completes (worktree file-claim conflict with a concurrent sibling
#     mission touching CLAUDE.md), so its absence is expected and MUST NOT
#     block commits/CI until that follow-up lands. Re-run with --report to
#     see the exact CLAUDE.md snippet expected once it's wired in.
#
# Usage:
#   scripts/validate-scripts-mission-integration.sh           # check (exit 1 on hard failure)
#   scripts/validate-scripts-mission-integration.sh --report  # verbose diagnostic dump, always exit 0
#
# Exit codes:
#   0  all hard checks passed (CLAUDE.md soft check may still warn)
#   1  one or more hard checks failed
#   2  usage error

set -uo pipefail

# Anchor to project root regardless of CWD (mix cmd umbrella context fix).
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT"
fi

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly MAGENTA='\033[0;35m'
readonly NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error()   { echo -e "${RED}[FAIL]${NC} $1"; }

CHECKS=0
VIOLATIONS=0
WARNINGS=0

MODE="${1:-check}"

case "$MODE" in
  check|""|--report)
    ;;
  *)
    echo "Usage: $0 [check|--report]"
    exit 2
    ;;
esac

REPORT=0
[[ "$MODE" == "--report" ]] && REPORT=1

SKILL_FILE=".claude/skills/scripts-mission/SKILL.md"
COMMAND_SPEC_FILE=".aiad/commands/scripts-mission.md"
WORKFLOW_FILE=".aiad/workflows/scripts-mission.workflow.md"
PROMPT_FILE=".aiad/prompts/scripts-consolidation-mission.prompt.md"
CLAUDE_MD_FILE="CLAUDE.md"
REQUIRED_ID='id: "scripts-mission"'

echo -e "${CYAN}🧵 /scripts-mission Integration Validation${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# helper: exists + non-empty
file_exists_nonempty() {
  local path="$1"
  [[ -f "$path" ]] || return 1
  [[ -s "$path" ]] || return 2
  return 0
}

# ═══════════════════════════════════════════════════
# SECTION 1: SKILL.md
# ═══════════════════════════════════════════════════
echo -e "${MAGENTA}[1/5] Skill Definition${NC}"
echo "────────────────────────────────────────────────────"
CHECKS=$((CHECKS + 1))
if file_exists_nonempty "$SKILL_FILE"; then
  LINES=$(wc -l < "$SKILL_FILE" | tr -d ' ')
  log_success "SKILL.md present and non-empty: $SKILL_FILE ($LINES lines)"
else
  rc=$?
  if [[ $rc -eq 1 ]]; then
    log_error "SKILL.md missing: $SKILL_FILE"
  else
    log_error "SKILL.md is empty: $SKILL_FILE"
  fi
  VIOLATIONS=$((VIOLATIONS + 1))
fi
echo ""

# ═══════════════════════════════════════════════════
# SECTION 2: Command spec
# ═══════════════════════════════════════════════════
echo -e "${MAGENTA}[2/5] Command Spec${NC}"
echo "────────────────────────────────────────────────────"
CHECKS=$((CHECKS + 1))
COMMAND_SPEC_OK=0
if file_exists_nonempty "$COMMAND_SPEC_FILE"; then
  LINES=$(wc -l < "$COMMAND_SPEC_FILE" | tr -d ' ')
  log_success "Command spec present and non-empty: $COMMAND_SPEC_FILE ($LINES lines)"
  COMMAND_SPEC_OK=1
else
  rc=$?
  if [[ $rc -eq 1 ]]; then
    log_error "Command spec missing: $COMMAND_SPEC_FILE"
  else
    log_error "Command spec is empty: $COMMAND_SPEC_FILE"
  fi
  VIOLATIONS=$((VIOLATIONS + 1))
fi

CHECKS=$((CHECKS + 1))
if [[ $COMMAND_SPEC_OK -eq 1 ]]; then
  # Command-spec formatting varies across this repo (some files use a
  # multi-line fenced ```yaml block, others inline the whole spec on one
  # backtick-wrapped line). Rather than assume one layout, find the first
  # `command-spec:` occurrence and check that `id: "scripts-mission"`
  # appears within a reasonable window (60 lines) after it -- robust to
  # both styles without a brittle YAML parser.
  HAS_SPEC_BLOCK_WITH_ID=0
  if grep -q 'command-spec:' "$COMMAND_SPEC_FILE"; then
    SPEC_LINE=$(grep -n 'command-spec:' "$COMMAND_SPEC_FILE" | head -1 | cut -d: -f1)
    WINDOW_END=$((SPEC_LINE + 60))
    if sed -n "${SPEC_LINE},${WINDOW_END}p" "$COMMAND_SPEC_FILE" | grep -qF "$REQUIRED_ID"; then
      HAS_SPEC_BLOCK_WITH_ID=1
    fi
  fi

  if [[ $HAS_SPEC_BLOCK_WITH_ID -eq 1 ]]; then
    log_success "command-spec YAML block found with $REQUIRED_ID"
  else
    log_error "Command spec missing 'command-spec:' block with $REQUIRED_ID"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi
else
  log_warning "Skipping command-spec content check (file missing/empty above)"
fi
echo ""

# ═══════════════════════════════════════════════════
# SECTION 3: Workflow
# ═══════════════════════════════════════════════════
echo -e "${MAGENTA}[3/5] Workflow${NC}"
echo "────────────────────────────────────────────────────"
CHECKS=$((CHECKS + 1))
if file_exists_nonempty "$WORKFLOW_FILE"; then
  LINES=$(wc -l < "$WORKFLOW_FILE" | tr -d ' ')
  log_success "Workflow present and non-empty: $WORKFLOW_FILE ($LINES lines)"
else
  rc=$?
  if [[ $rc -eq 1 ]]; then
    log_error "Workflow missing: $WORKFLOW_FILE"
  else
    log_error "Workflow is empty: $WORKFLOW_FILE"
  fi
  VIOLATIONS=$((VIOLATIONS + 1))
fi
echo ""

# ═══════════════════════════════════════════════════
# SECTION 4: Prompt template (integrity sanity check)
# ═══════════════════════════════════════════════════
echo -e "${MAGENTA}[4/5] Prompt Template${NC}"
echo "────────────────────────────────────────────────────"
CHECKS=$((CHECKS + 1))
PROMPT_OK=0
if file_exists_nonempty "$PROMPT_FILE"; then
  LINES=$(wc -l < "$PROMPT_FILE" | tr -d ' ')
  log_success "Prompt present and non-empty: $PROMPT_FILE ($LINES lines)"
  PROMPT_OK=1
else
  rc=$?
  if [[ $rc -eq 1 ]]; then
    log_error "Prompt missing: $PROMPT_FILE"
  else
    log_error "Prompt is empty: $PROMPT_FILE"
  fi
  VIOLATIONS=$((VIOLATIONS + 1))
fi

CHECKS=$((CHECKS + 1))
if [[ $PROMPT_OK -eq 1 ]]; then
  MISSING_HEADERS=()
  for header in "## 27. MIGRATION STRATEGY" "## 39. FIRST ACTIONS"; do
    if ! grep -qF "$header" "$PROMPT_FILE"; then
      MISSING_HEADERS+=("$header")
    fi
  done

  if [[ ${#MISSING_HEADERS[@]} -eq 0 ]]; then
    log_success "Prompt section-header sanity check passed (not truncated/corrupted)"
  else
    for h in "${MISSING_HEADERS[@]}"; do
      log_error "Prompt missing expected section header: $h"
    done
    VIOLATIONS=$((VIOLATIONS + ${#MISSING_HEADERS[@]}))
  fi
else
  log_warning "Skipping prompt integrity check (file missing/empty above)"
fi
echo ""

# ═══════════════════════════════════════════════════
# SECTION 5: Cross-references
# ═══════════════════════════════════════════════════
echo -e "${MAGENTA}[5/5] Cross-References${NC}"
echo "────────────────────────────────────────────────────"

CHECKS=$((CHECKS + 1))
if [[ $COMMAND_SPEC_OK -eq 1 ]]; then
  if grep -qF "$PROMPT_FILE" "$COMMAND_SPEC_FILE"; then
    log_success "Command spec references prompt path: $PROMPT_FILE"
  else
    log_error "Command spec does not mention prompt path: $PROMPT_FILE"
    VIOLATIONS=$((VIOLATIONS + 1))
  fi
else
  log_warning "Skipping command-spec -> prompt cross-reference check (command spec missing/empty above)"
fi

# Soft/informational check: CLAUDE.md functional-layer cross-reference.
# NOT counted toward pass/fail -- this line is added by a separate
# coordinating session after this mission completes. Reported as a WARNING
# only so the validator stays green while that follow-up is pending.
CHECKS=$((CHECKS + 1))
CLAUDE_MD_HAS_ALL_REFS=1
if [[ -f "$CLAUDE_MD_FILE" ]]; then
  for path in "$SKILL_FILE" "$COMMAND_SPEC_FILE" "$WORKFLOW_FILE" "$PROMPT_FILE"; do
    if ! grep -qF "$path" "$CLAUDE_MD_FILE"; then
      CLAUDE_MD_HAS_ALL_REFS=0
      break
    fi
  done
else
  CLAUDE_MD_HAS_ALL_REFS=0
fi

if [[ $CLAUDE_MD_HAS_ALL_REFS -eq 1 ]]; then
  log_success "CLAUDE.md functional-layer cross-reference present for /scripts-mission (informational)"
else
  log_warning "CLAUDE.md functional-layer cross-reference for /scripts-mission not (yet) present -- informational only, does NOT fail this check. Expected line once wired in:"
  log_warning "  Functional layer: skill \`$SKILL_FILE\` . spec \`$COMMAND_SPEC_FILE\` . prompt \`$PROMPT_FILE\` . workflow \`$WORKFLOW_FILE\`."
  WARNINGS=$((WARNINGS + 1))
fi
echo ""

if [[ $REPORT -eq 1 ]]; then
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo -e "${CYAN}=== Full Diagnostic Report ===${NC}"
  echo ""
  for f in "$SKILL_FILE" "$COMMAND_SPEC_FILE" "$WORKFLOW_FILE" "$PROMPT_FILE" "$CLAUDE_MD_FILE"; do
    if [[ -f "$f" ]]; then
      echo "  $f -> exists, $(wc -l < "$f" | tr -d ' ') lines, $(wc -c < "$f" | tr -d ' ') bytes"
    else
      echo "  $f -> MISSING"
    fi
  done
  echo ""
fi

# ═══════════════════════════════════════════════════
# SUMMARY
# ═══════════════════════════════════════════════════
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${CYAN}/scripts-mission Integration Validation Summary${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Checks run:  $CHECKS"
echo "  Violations:  $VIOLATIONS"
echo "  Warnings:    $WARNINGS"
echo ""

if [[ $REPORT -eq 1 ]]; then
  echo -e "${CYAN}(report mode: exiting 0 regardless of findings above)${NC}"
  exit 0
fi

if [[ $VIOLATIONS -gt 0 ]]; then
  echo -e "${RED}🚨 /scripts-mission INTEGRATION FAILED: $VIOLATIONS violation(s)${NC}"
  echo -e "${RED}All four artifacts (skill, command spec, workflow, prompt) must exist,${NC}"
  echo -e "${RED}be non-empty, and cross-reference each other consistently.${NC}"
  exit 1
elif [[ $WARNINGS -gt 0 ]]; then
  echo -e "${YELLOW}⚠️  /scripts-mission integration passed with $WARNINGS warning(s)${NC}"
  exit 0
else
  echo -e "${GREEN}✅ /scripts-mission integration validated -- all artifacts consistent${NC}"
  exit 0
fi
