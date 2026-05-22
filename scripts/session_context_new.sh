#!/bin/bash

# Session Context File Generator
# Generates properly timestamped session context files
# Version: 1.0.0 | Created: 2026-05-22
# Format: YYYY-MM-DD-{slug}.md (aligned with 97.5% of existing files)

set -uo pipefail

# ─── Color codes ───────────────────────────────────────────────────────────

RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

# ─── Configuration ─────────────────────────────────────────────────────────

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    printf "${RED}Error: Not in a git repository${NC}\n" >&2
    exit 1
}

SESSION_CONTEXT_DIR="$REPO_ROOT/.claude/session-context"
EDITOR="${EDITOR:-vim}"
TEMPLATE_STYLE="default"  # Can be: default, minimal, full

# ─── Argument parsing ──────────────────────────────────────────────────────

show_help() {
    cat << 'HELP'
Usage: scripts/session_context_new.sh <slug> [OPTIONS]

Generate a new session context file with proper timestamp format.

ARGUMENTS:
  <slug>                   Kebab-case description (a-z, 0-9, hyphens)
                          Used in filename: YYYY-MM-DD-<slug>.md

OPTIONS:
  --editor vim|nano|code   Override default editor (default: $EDITOR or vim)
  --template minimal       Use minimal template (title + empty body)
  --template full          Use full template with sections
  --dry-run               Show what would be created, don't create file
  --help                  Show this help message

EXAMPLES:
  scripts/session_context_new.sh embodiment-phase2-iie-committed
  scripts/session_context_new.sh dashboard-implementation --editor code
  scripts/session_context_new.sh final-ma-dd --dry-run

HELP
}

# ─── Parse arguments ───────────────────────────────────────────────────────

SLUG=""
DRY_RUN=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help|-h)
            show_help
            exit 0
            ;;
        --editor)
            EDITOR="${2:-vim}"
            shift 2
            ;;
        --template)
            TEMPLATE_STYLE="${2:-default}"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        --*)
            printf "${RED}Unknown option: $1${NC}\n" >&2
            show_help >&2
            exit 1
            ;;
        *)
            if [[ -z "$SLUG" ]]; then
                SLUG="$1"
            else
                printf "${RED}Error: multiple positional arguments${NC}\n" >&2
                show_help >&2
                exit 1
            fi
            shift
            ;;
    esac
done

# ─── Validate slug ─────────────────────────────────────────────────────────

if [[ -z "$SLUG" ]]; then
    printf "${RED}Error: <slug> argument required${NC}\n" >&2
    show_help >&2
    exit 1
fi

if ! [[ "$SLUG" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
    printf "${RED}Error: slug must be kebab-case (a-z, 0-9, hyphens)${NC}\n" >&2
    printf "${RED}Invalid slug: %s${NC}\n" "$SLUG" >&2
    printf "\n${CYAN}Examples of valid slugs:${NC}\n" >&2
    printf "${CYAN}  - embodiment-phase2-iie${NC}\n" >&2
    printf "${CYAN}  - dashboard-implementation${NC}\n" >&2
    printf "${CYAN}  - final-ma-dd${NC}\n" >&2
    exit 1
fi

# ─── Generate timestamp ────────────────────────────────────────────────────

# YYYY-MM-DD (ISO 8601) - aligns with 97.5% of existing files
DATE=$(date +"%Y-%m-%d" 2>/dev/null || {
    printf "${RED}Error: failed to generate date${NC}\n" >&2
    exit 1
})

TIMESTAMP="$DATE"
FILENAME="${TIMESTAMP}-${SLUG}.md"
FILEPATH="$SESSION_CONTEXT_DIR/$FILENAME"

# ─── Validate no collision ─────────────────────────────────────────────────

# Check if exact same filename already exists
if [[ -f "$FILEPATH" ]]; then
    printf "${YELLOW}Warning: file with name %s already exists${NC}\n" "$FILENAME" >&2
    printf "${YELLOW}Suggesting alternative with counter...${NC}\n" >&2

    # Add counter until we find a free filename
    for i in {2..99}; do
        ALT_FILENAME="${TIMESTAMP}-${SLUG}-${i}.md"
        ALT_FILEPATH="$SESSION_CONTEXT_DIR/$ALT_FILENAME"

        if [[ ! -f "$ALT_FILEPATH" ]]; then
            printf "${GREEN}✓ Using alternative: %s${NC}\n" "$ALT_FILENAME" >&2
            FILENAME="$ALT_FILENAME"
            FILEPATH="$ALT_FILEPATH"
            break
        fi
    done

    # If still colliding, use timestamp suffix
    if [[ -f "$FILEPATH" ]]; then
        TIME_SUFFIX=$(date +"%H%M%S")
        ALT_FILENAME="${TIMESTAMP}-${TIME_SUFFIX}-${SLUG}.md"
        ALT_FILEPATH="$SESSION_CONTEXT_DIR/$ALT_FILENAME"
        printf "${GREEN}✓ Using timestamp suffix: %s${NC}\n" "$ALT_FILENAME" >&2
        FILENAME="$ALT_FILENAME"
        FILEPATH="$ALT_FILEPATH"
    fi
fi

# ─── Verify directory exists ───────────────────────────────────────────────

if [[ ! -d "$SESSION_CONTEXT_DIR" ]]; then
    printf "${RED}Error: directory does not exist: %s${NC}\n" "$SESSION_CONTEXT_DIR" >&2
    exit 1
fi

# ─── Dry-run mode ─────────────────────────────────────────────────────────

if [[ "$DRY_RUN" == 1 ]]; then
    printf "${CYAN}[DRY-RUN]${NC} Would create:\n" >&2
    printf "${CYAN}  Path: %s${NC}\n" "$FILEPATH" >&2
    printf "${CYAN}  Size: ~500 bytes (template)${NC}\n" >&2
    printf "${CYAN}  Editor: %s${NC}\n" "$EDITOR" >&2
    exit 0
fi

# ─── Generate template content ─────────────────────────────────────────────

generate_default_template() {
    local title="$1"
    local timestamp="$2"

    cat << TEMPLATE
# $title

**Date**: $timestamp
**Status**: In Progress

---

## Summary

[Brief overview of the session work]

---

## Key Achievements

- [Achievement 1]
- [Achievement 2]
- [Achievement 3]

---

## Technical Details

[Detailed technical information, code examples, decisions]

---

## Next Steps

- [ ] Follow-up item 1
- [ ] Follow-up item 2
- [ ] Follow-up item 3

---

## References

- Issue/PR: [link]
- Related sessions: [links]

TEMPLATE
}

generate_minimal_template() {
    local title="$1"
    local timestamp="$2"

    cat << TEMPLATE
# $title

**Date**: $timestamp

---

[Your session notes here]

TEMPLATE
}

generate_full_template() {
    local title="$1"
    local timestamp="$2"

    cat << TEMPLATE
# $title

**Date**: $timestamp
**Worktree**: [worktree path if applicable]
**Status**: [In Progress | Complete | Pending Review]

---

## Executive Summary

[1-2 sentence mission statement]

---

## Objectives

1. [Primary objective]
2. [Secondary objective]
3. [Tertiary objective]

---

## Approach & Methodology

[How you approached this work]

---

## Key Achievements

- [Major achievement 1]
  - [Supporting detail]
- [Major achievement 2]
  - [Supporting detail]
- [Major achievement 3]
  - [Supporting detail]

---

## Technical Implementation

### Architecture Decisions

[Key architectural choices and rationale]

### Code Changes

[Summary of code modifications, files touched, patterns used]

\`\`\`
[Code example if relevant]
\`\`\`

### Testing & Validation

[How changes were validated, test coverage, manual testing]

---

## Metrics & Performance

| Metric | Before | After | Notes |
|--------|--------|-------|-------|
| [Metric 1] | — | — | — |
| [Metric 2] | — | — | — |

---

## Challenges & Resolutions

### Challenge 1
**Problem**: [Description]
**Resolution**: [How it was solved]
**Learning**: [What was learned]

### Challenge 2
**Problem**: [Description]
**Resolution**: [How it was solved]
**Learning**: [What was learned]

---

## Integration & Deployment

- **Branch**: [branch name]
- **Commits**: [commit hashes or count]
- **Deployment**: [When/how deployed]
- **Status**: [Status post-deployment]

---

## Quality & Compliance

- Doctrine Pillars: ✅ [list of pillars validated]
- Pre-commit Hooks: ✅ [All passed]
- CI/CD Status: ✅ [All green]
- Test Coverage: [Percentage]

---

## Next Steps & Follow-ups

- [ ] [Item 1]
- [ ] [Item 2]
- [ ] [Item 3]

---

## References

**Issues**: [#123, #456]
**Related PRs**: [MR !123]
**Related Sessions**: [link to related session contexts]
**Documentation**: [links to relevant docs]

---

## Session Timeline

**Start**: [Time]
**End**: [Time]
**Duration**: [X hours]
**Parallel Sessions**: [If any]

TEMPLATE
}

# ─── Select template based on style ────────────────────────────────────────

TITLE=$(echo "$SLUG" | sed -E 's/-/ /g; s/(^|[[:space:]])([a-z])/\1\U\2/g')

case "$TEMPLATE_STYLE" in
    minimal)
        CONTENT=$(generate_minimal_template "$TITLE" "$TIMESTAMP")
        ;;
    full)
        CONTENT=$(generate_full_template "$TITLE" "$TIMESTAMP")
        ;;
    default|*)
        CONTENT=$(generate_default_template "$TITLE" "$TIMESTAMP")
        ;;
esac

# ─── Write file ────────────────────────────────────────────────────────────

if ! printf '%s\n' "$CONTENT" > "$FILEPATH"; then
    printf "${RED}Error: failed to create file: %s${NC}\n" "$FILEPATH" >&2
    exit 1
fi

printf "${GREEN}✓ Created: %s${NC}\n" "$FILEPATH" >&2
printf "${GREEN}✓ Timestamp: %s${NC}\n" "$TIMESTAMP" >&2
printf "${GREEN}✓ Template: %s${NC}\n" "$TEMPLATE_STYLE" >&2
printf "\n"

# ─── Open in editor ────────────────────────────────────────────────────────

if ! command -v "$EDITOR" >/dev/null 2>&1; then
    printf "${YELLOW}Warning: editor not found: %s${NC}\n" "$EDITOR" >&2
    printf "${YELLOW}File created at: %s${NC}\n" "$FILEPATH" >&2
    printf "${YELLOW}Open manually to edit${NC}\n" >&2
    exit 0
fi

printf "${CYAN}Opening in %s...${NC}\n" "$EDITOR" >&2
"$EDITOR" "$FILEPATH"

# ─── Post-creation info ────────────────────────────────────────────────────

printf "\n${GREEN}Session context file ready for git:${NC}\n" >&2
printf "${CYAN}  git add %s${NC}\n" "$FILEPATH" >&2
printf "${CYAN}  git commit -m 'docs(session): %s'${NC}\n" "$SLUG" >&2

exit 0
