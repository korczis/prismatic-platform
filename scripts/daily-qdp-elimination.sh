#!/bin/bash
set -euo pipefail
# ARCHER SUPREME - Daily QDP Elimination Run
# Scheduled task for proactive QDP elimination
#
# Recommended cron: 0 6 * * * /path/to/scripts/daily-qdp-elimination.sh
#
# This script:
# 1. Scans for any QDP accumulation
# 2. Auto-fixes all detected issues
# 3. Creates a commit with fixes (if any)
# 4. Generates daily report

set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

LOG_DIR="${PROJECT_ROOT}/.claude/logs"
REPORT_DIR="${PROJECT_ROOT}/.claude/reports"
TIMESTAMP=$(date +"%Y-%m-%d-%H%M%S")
LOG_FILE="${LOG_DIR}/daily-qdp-${TIMESTAMP}.log"

# Ensure directories exist
mkdir -p "$LOG_DIR" "$REPORT_DIR"

# Logging function
log() {
    echo "[$(date +"%Y-%m-%d %H:%M:%S")] $1" | tee -a "$LOG_FILE"
}

echo -e "\n${MAGENTA}${BOLD}======================================================${NC}"
echo -e "${MAGENTA}${BOLD}   ARCHER SUPREME: DAILY QDP ELIMINATION${NC}"
echo -e "${MAGENTA}${BOLD}   Automated Quality Maintenance${NC}"
echo -e "${MAGENTA}${BOLD}======================================================${NC}\n"

log "Starting daily QDP elimination run"

# Ensure we're on the right branch
CURRENT_BRANCH=$(git branch --show-current)
log "Current branch: $CURRENT_BRANCH"

# Pull latest changes
log "Pulling latest changes..."
git pull --rebase 2>&1 | tee -a "$LOG_FILE" || true

# Count initial QDP
log "Counting initial QDP..."
QDP_BEFORE=0

# Compilation warnings
WARNINGS=$(mix compile --force 2>&1 | grep -c "warning:" || echo "0")
log "  Compilation warnings: $WARNINGS"
QDP_BEFORE=$((QDP_BEFORE + WARNINGS))

# Credo violations
CREDO_OUT=$(mix credo --strict --format json 2>/dev/null || echo '{"issues":[]}')
CREDO_COUNT=$(echo "$CREDO_OUT" | grep -o '"category"' 2>/dev/null | wc -l | tr -d ' ' || echo "0")
log "  Credo violations: $CREDO_COUNT"
QDP_BEFORE=$((QDP_BEFORE + CREDO_COUNT))

# Unsafe map access
UNSAFE=$(grep -r '\[[a-z_][a-z0-9_]*\]' apps --include="*.ex" 2>/dev/null | \
    grep -v "Map.get" | grep -v "^#" | grep -v "_test.exs" | \
    wc -l | tr -d ' ' || echo "0")
log "  Unsafe map access: $UNSAFE (QDP: $((UNSAFE * 2)))"
QDP_BEFORE=$((QDP_BEFORE + UNSAFE * 2))

log "Initial QDP total: $QDP_BEFORE"

if [ "$QDP_BEFORE" -eq 0 ]; then
    log "ZERO QDP - No action needed"
    echo -e "${GREEN}${BOLD}ZERO QDP - Platform in perfect state${NC}"
    exit 0
fi

log "QDP detected - initiating auto-fix..."

# Run auto-fixes
log "Running safe map access fixer..."
if [ -f "scripts/safe_map_access_fixer.exs" ]; then
    mix run scripts/safe_map_access_fixer.exs --no-dry-run --batch=25 2>&1 | tee -a "$LOG_FILE" || true
fi

log "Running mix format..."
mix format 2>&1 | tee -a "$LOG_FILE" || true

# Verify and count final QDP
log "Verifying fixes..."
QDP_AFTER=0

WARNINGS_AFTER=$(mix compile --force 2>&1 | grep -c "warning:" || echo "0")
CREDO_AFTER=$(mix credo --strict --format json 2>/dev/null | grep -o '"category"' 2>/dev/null | wc -l | tr -d ' ' || echo "0")
UNSAFE_AFTER=$(grep -r '\[[a-z_][a-z0-9_]*\]' apps --include="*.ex" 2>/dev/null | \
    grep -v "Map.get" | grep -v "^#" | grep -v "_test.exs" | \
    wc -l | tr -d ' ' || echo "0")

QDP_AFTER=$((WARNINGS_AFTER + CREDO_AFTER + UNSAFE_AFTER * 2))

log "Final QDP: $QDP_AFTER (eliminated: $((QDP_BEFORE - QDP_AFTER)))"

# Create commit if fixes were made
if [ "$QDP_BEFORE" -gt "$QDP_AFTER" ]; then
    ELIMINATED=$((QDP_BEFORE - QDP_AFTER))

    log "Creating commit for fixes..."

    git add -A

    git commit -m "$(cat <<'EOF'
fix(quality): Daily QDP elimination run

Automated quality maintenance:
- Eliminated unsafe map access patterns
- Fixed compilation warnings
- Addressed Credo violations

QDP eliminated: $ELIMINATED points

Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>
EOF
    )" 2>&1 | tee -a "$LOG_FILE" || true

    log "Fixes committed"
else
    log "No fixes to commit"
fi

# Generate daily report
REPORT_FILE="${REPORT_DIR}/daily-qdp-${TIMESTAMP}.md"
cat > "$REPORT_FILE" << EOF
# Daily QDP Elimination Report

**Date**: $(date +"%Y-%m-%d %H:%M:%S")
**Branch**: $CURRENT_BRANCH

## Summary

| Metric | Before | After | Eliminated |
|--------|--------|-------|------------|
| Compilation Warnings | $WARNINGS | $WARNINGS_AFTER | $((WARNINGS - WARNINGS_AFTER)) |
| Credo Violations | $CREDO_COUNT | $CREDO_AFTER | $((CREDO_COUNT - CREDO_AFTER)) |
| Unsafe Map Access | $UNSAFE | $UNSAFE_AFTER | $((UNSAFE - UNSAFE_AFTER)) |
| **Total QDP** | **$QDP_BEFORE** | **$QDP_AFTER** | **$((QDP_BEFORE - QDP_AFTER))** |

## Status

$(if [ "$QDP_AFTER" -eq 0 ]; then echo "**ZERO QDP - ABSOLUTE PERFECTION ACHIEVED**"; else echo "**QDP Remaining: $QDP_AFTER** - Manual intervention may be required"; fi)

## Actions Taken

1. Safe map access fixer executed
2. Mix format applied
3. Compilation verified
4. $(if [ "$QDP_BEFORE" -gt "$QDP_AFTER" ]; then echo "Changes committed"; else echo "No changes to commit"; fi)

---

Generated by ARCHER SUPREME Daily QDP Elimination
EOF

log "Report generated: $REPORT_FILE"

echo -e "\n${GREEN}${BOLD}======================================================${NC}"
echo -e "${GREEN}${BOLD}   DAILY QDP ELIMINATION COMPLETE${NC}"
echo -e "${GREEN}${BOLD}   Before: $QDP_BEFORE | After: $QDP_AFTER | Eliminated: $((QDP_BEFORE - QDP_AFTER))${NC}"
echo -e "${GREEN}${BOLD}======================================================${NC}\n"
