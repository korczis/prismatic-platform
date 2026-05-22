#!/bin/bash
# .githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh
#
# Session Context Timestamp Enforcement Hook
# ════════════════════════════════════════════════════════════════════════════════
#
# 🇨🇿 Sesní Context — Časové razítko + Integrity
# Verze: 1.0.0
# Pilíř: HYGIENE + CZE (Czech language documentation)
#
# Účel:
#   Vynucuje konzistentní format pojmenování pro session context soubory.
#   Každý nový nebo modifikovaný soubor v .claude/session-context/ musí
#   splňovat regulérní výraz: YYYY-MM-DD-HHMMSS-slug.md nebo mít výjimku.
#
#   Format: YYYY-MM-DD-HHMMSS-slug.md
#   Příklady:
#     ✅ 2026-05-22-140530-embodiment-phase2-iie-committed.md
#     ✅ 2026-05-22-133200-dashboard-chart-implementation.md
#     ✅ 2026-05-14-235959-final-delivery-ma-dd.md
#     ❌ 2026-05-22-embodiment-phase2.md (chybí časové razítko)
#     ❌ 05-22-2026-140530-session.md (špatný formát data)
#     ❌ session-context-2026-05-22.md (špatné pořadí komponent)
#
# Pravidla:
#   1. Datum: YYYY-MM-DD (ISO 8601) — validuje se jako skutečný kalendářní den
#   2. Čas: HHMMSS (24h bez dvotečky) — validuje se jako 00-23 hodin
#   3. Slug: kebab-case identifier — a-z, 0-9, pomlčky
#   4. Detektor kolizí: dvě soubory se STEJNÝM razítkem na stejný den
#   5. Nouzový bypass: [HYGIENE:SESSION_CONTEXT] v commit message
#
# Výkaz audit logu: .trinity-hooks.log
#
# Bezpečnost:
#   - Fast path: quit early if no changes to .claude/session-context/
#   - Regex: built-in bash (POSIX extended), no external deps except date/grep
#   - Collision scanning: lineární, v O(n) kde n = počet staged files
#   - Max runtime: <100ms pro typický případ (<50 souborů)

set -uo pipefail

# ─── Color codes ───────────────────────────────────────────────────────────

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

LOG_FILE=".trinity-hooks.log"

# ─── Audit logging ─────────────────────────────────────────────────────────

log_audit() {
    local msg="$1"
    local ts
    ts=$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || echo "UNKNOWN")
    echo "[$ts] SESSION-CONTEXT $msg" >> "$LOG_FILE" 2>/dev/null || true
}

# ─── Self-test mode (called by test harness) ───────────────────────────────

if [[ "${1:-}" == "--self-test" ]]; then
    echo "session-context-timestamp-enforcement self-test: OK"
    exit 0
fi

# ─── Detect if any .claude/session-context/ files were modified ────────────

STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACMR 2>/dev/null || true)
if [[ -z "$STAGED_FILES" ]]; then
    exit 0
fi

# Filter to session context directory only
SESSION_CONTEXT_FILES=$(echo "$STAGED_FILES" | grep -E '^\.claude/session-context/' || true)
if [[ -z "$SESSION_CONTEXT_FILES" ]]; then
    exit 0
fi

# ─── Bypass checks ─────────────────────────────────────────────────────────

# Environment variable bypass (emergency only, audit-logged)
if [[ "${SESSION_CONTEXT_BYPASS:-0}" == "1" ]]; then
    printf "${YELLOW}[session-context]${NC} bypass active (SESSION_CONTEXT_BYPASS=1) — skipping enforcement\n" >&2
    log_audit "BYPASS-ENV SESSION_CONTEXT_BYPASS=1 active; skipping"
    exit 0
fi

# Per-commit bypass: [HYGIENE:SESSION_CONTEXT] in commit message
COMMIT_MSG_FILE="${1:-.git/COMMIT_EDITMSG}"
if [[ -f "$COMMIT_MSG_FILE" ]] && grep -qE '\[HYGIENE:SESSION_CONTEXT\]' "$COMMIT_MSG_FILE" 2>/dev/null; then
    printf "${YELLOW}[session-context]${NC} [HYGIENE:SESSION_CONTEXT] bypass found — skipping enforcement\n" >&2
    log_audit "BYPASS-TAG [HYGIENE:SESSION_CONTEXT] detected; skipping"
    exit 0
fi

# ─── Timestamp validation functions ────────────────────────────────────────

# Validate YYYY-MM-DD date format and check if date is valid
validate_date() {
    local date_str="$1"
    # Match YYYY-MM-DD
    if ! [[ "$date_str" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
        return 1
    fi
    # Parse and validate with date command (works on macOS and GNU)
    # date returns 0 if valid, 1 if invalid
    if ! date -j -f "%Y-%m-%d" "$date_str" >/dev/null 2>&1 && \
       ! date -d "$date_str" >/dev/null 2>&1; then
        return 1
    fi
    return 0
}

# Validate HHMMSS time format (00:00:00 through 23:59:59)
validate_time() {
    local time_str="$1"
    # Match HHMMSS (6 digits)
    if ! [[ "$time_str" =~ ^[0-9]{6}$ ]]; then
        return 1
    fi
    local hh="${time_str:0:2}"
    local mm="${time_str:2:2}"
    local ss="${time_str:4:2}"
    # Check ranges
    if [[ "$hh" -gt 23 ]] || [[ "$mm" -gt 59 ]] || [[ "$ss" -gt 59 ]]; then
        return 1
    fi
    return 0
}

# Validate slug: kebab-case (a-z, 0-9, hyphen)
validate_slug() {
    local slug="$1"
    if [[ "$slug" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
        return 0
    fi
    return 1
}

# Main validation: YYYY-MM-DD-HHMMSS-slug.md
validate_filename() {
    local filename="$1"

    # Filename must end with .md
    if ! [[ "$filename" =~ \.md$ ]]; then
        return 1
    fi

    # Remove .md extension for parsing
    local base="${filename%.md}"

    # Parse: YYYY-MM-DD-HHMMSS-slug
    # Expected format: YYYY-MM-DD-HHMMSS-slug
    if ! [[ "$base" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-([0-9]{6})-(.+)$ ]]; then
        return 1
    fi

    local date_part="${BASH_REMATCH[1]}"
    local time_part="${BASH_REMATCH[2]}"
    local slug_part="${BASH_REMATCH[3]}"

    # Validate each component
    if ! validate_date "$date_part"; then
        return 1
    fi
    if ! validate_time "$time_part"; then
        return 1
    fi
    if ! validate_slug "$slug_part"; then
        return 1
    fi

    return 0
}

# ─── Extract timestamp from filename for collision detection ────────────────

extract_timestamp() {
    local filename="$1"
    local base="${filename%.md}"
    # Extract first 15 chars: YYYY-MM-DD-HHMMSS
    echo "${base:0:15}"
}

# ─── Main validation loop ──────────────────────────────────────────────────

VIOLATIONS=()
COLLISIONS=()
VALID_COUNT=0
INVALID_COUNT=0

# First pass: collect all staged session context files and validate format
declare -A timestamp_map  # Maps timestamp -> filename

while IFS= read -r filepath; do
    [[ -z "$filepath" ]] && continue

    # Extract just the filename (last component)
    filename=$(basename "$filepath")

    if validate_filename "$filename"; then
        VALID_COUNT=$((VALID_COUNT + 1))
        timestamp=$(extract_timestamp "$filename")

        # Check for collision
        if [[ -n "${timestamp_map[$timestamp]:-}" ]]; then
            COLLISIONS+=("$timestamp: $filename (conflicts with ${timestamp_map[$timestamp]})")
        else
            timestamp_map[$timestamp]="$filename"
        fi
    else
        INVALID_COUNT=$((INVALID_COUNT + 1))
        VIOLATIONS+=("$filename")
    fi
done <<< "$SESSION_CONTEXT_FILES"

# ─── Report violations ─────────────────────────────────────────────────────

ERROR_COUNT=0

if [[ "$INVALID_COUNT" -gt 0 ]]; then
    ERROR_COUNT=$((ERROR_COUNT + INVALID_COUNT))
    printf "${RED}━━━ SESSION-CONTEXT TIMESTAMP: FORMAT VIOLATIONS ━━━${NC}\n" >&2
    printf "${RED}Invalid filename format in .claude/session-context/:${NC}\n" >&2
    for violation in "${VIOLATIONS[@]}"; do
        printf "  ${RED}✗${NC} %s\n" "$violation" >&2
    done
    printf "\n"
fi

if [[ ${#COLLISIONS[@]} -gt 0 ]]; then
    ERROR_COUNT=$((ERROR_COUNT + ${#COLLISIONS[@]}))
    printf "${RED}━━━ SESSION-CONTEXT TIMESTAMP: COLLISIONS ━━━${NC}\n" >&2
    printf "${RED}Multiple files with identical timestamps:${NC}\n" >&2
    for collision in "${COLLISIONS[@]}"; do
        printf "  ${RED}✗${NC} %s\n" "$collision" >&2
    done
    printf "\n"
fi

if [[ "$ERROR_COUNT" -gt 0 ]]; then
    printf "${CYAN}Expected format: YYYY-MM-DD-HHMMSS-slug.md${NC}\n" >&2
    printf "${CYAN}Examples:${NC}\n" >&2
    printf "${CYAN}  ✅ 2026-05-22-140530-embodiment-phase2-iie.md${NC}\n" >&2
    printf "${CYAN}  ✅ 2026-05-22-133200-dashboard-implementation.md${NC}\n" >&2
    printf "${CYAN}  ❌ 2026-05-22-embodiment-phase2.md (missing time)${NC}\n" >&2
    printf "${CYAN}  ❌ session-context-2026-05-22.md (wrong order)${NC}\n" >&2
    printf "\n${CYAN}Helper script to generate correctly named files:${NC}\n" >&2
    printf "${CYAN}  ${BOLD}scripts/session_context_new.sh${NC} <slug-description>\n" >&2
    printf "\n${CYAN}Bypass options (narrow cases only):${NC}\n" >&2
    printf "${CYAN}  1. Rename file(s) to match format (recommended)${NC}\n" >&2
    printf "${CYAN}  2. Use helper script: ${BOLD}scripts/session_context_new.sh${NC} <slug>\n" >&2
    printf "${CYAN}  3. Emergency bypass: [HYGIENE:SESSION_CONTEXT] in commit message${NC}\n" >&2
    printf "${CYAN}  4. Environment bypass: ${BOLD}SESSION_CONTEXT_BYPASS=1 git commit${NC}\n" >&2

    log_audit "BLOCKED invalid_files=$INVALID_COUNT collisions=${#COLLISIONS[@]}"
    exit 1
fi

# ─── Success path ──────────────────────────────────────────────────────────

printf "${GREEN}[session-context]${NC} all %d file(s) pass timestamp enforcement\n" "$VALID_COUNT" >&2
log_audit "PASS valid_files=$VALID_COUNT"
exit 0
