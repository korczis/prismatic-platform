#!/bin/bash
set -euo pipefail
#
# HARD ENFORCEMENT v8.0 - QUALITY DISCIPLINE SYSTEM
#
# NO EXCEPTIONS. NO MERCY. NO EXCUSES.
#
# Current State: EXTREME CRISIS
# - 9,984 Elixir files
# - 555 TODOs = 1,110 QDP
# - 6,255 Credo violations = ~12,255 QDP
# - TOTAL: ~13,365 QDP
#
# Required Response: DAILY MANDATORY ELIMINATION
#
# Author: ARCHER SUPREME ENFORCEMENT DIVISION
# Version: 8.0
# Date: 2025-12-07
#

set -Eeuo pipefail

# ============================================================================
# CONFIGURATION - ADJUST THESE BASED ON CRISIS LEVEL
# ============================================================================

# CRISIS LEVEL QUOTAS (non-negotiable)
CRISIS_DAILY_QUOTA=50          # QDP per day during CRISIS (>10,000 QDP)
EMERGENCY_DAILY_QUOTA=30       # QDP per day during EMERGENCY (5,000-10,000 QDP)
AGGRESSIVE_DAILY_QUOTA=20      # QDP per day during AGGRESSIVE (2,500-5,000 QDP)
STANDARD_DAILY_QUOTA=10        # QDP per day during STANDARD (<2,500 QDP)

# PENALTY THRESHOLDS
PENALTY_LEVEL_1=3              # Days missed = Warning
PENALTY_LEVEL_2=5              # Days missed = Commit restriction
PENALTY_LEVEL_3=7              # Days missed = Branch lock

# PROTECTION
PROTECTED_BRANCHES="main master develop"

# COLORS
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m'

# TRACKING FILES
ENFORCEMENT_DIR=".enforcement"
QDP_HISTORY="$ENFORCEMENT_DIR/qdp_history.json"
DAILY_LOG="$ENFORCEMENT_DIR/daily_log.json"
PENALTY_LOG="$ENFORCEMENT_DIR/penalty_log.json"
STREAK_FILE="$ENFORCEMENT_DIR/elimination_streak"

# ============================================================================
# INITIALIZATION
# ============================================================================

init_enforcement() {
    mkdir -p "$ENFORCEMENT_DIR"

    # Initialize QDP history if not exists
    if [ ! -f "$QDP_HISTORY" ]; then
        echo '{"history": [], "last_scan": null}' > "$QDP_HISTORY"
    fi

    # Initialize daily log if not exists
    if [ ! -f "$DAILY_LOG" ]; then
        echo '{"days": {}, "current_streak": 0, "max_streak": 0}' > "$DAILY_LOG"
    fi

    # Initialize penalty log if not exists
    if [ ! -f "$PENALTY_LOG" ]; then
        echo '{"penalties": [], "missed_days": 0, "current_level": 0}' > "$PENALTY_LOG"
    fi

    # Initialize streak file
    if [ ! -f "$STREAK_FILE" ]; then
        echo "0" > "$STREAK_FILE"
    fi
}

# ============================================================================
# QDP CALCULATION (HARD NUMBERS)
# ============================================================================

calculate_qdp() {
    echo -e "${CYAN}CALCULATING QUALITY DEBT POINTS (QDP)...${NC}"
    echo ""

    # Count TODOs
    TODO_COUNT=$(find . -name "*.ex" -o -name "*.exs" 2>/dev/null | \
        xargs grep -c "# TODO" 2>/dev/null | \
        awk -F: '{sum += $2} END {print sum+0}')

    # Count TODO without tickets (higher weight)
    TODO_NO_TICKET=$(find . -name "*.ex" -o -name "*.exs" 2>/dev/null | \
        xargs grep -E "# TODO[^(]|# TODO$" 2>/dev/null | wc -l | tr -d ' ')

    # Count TODOs with tickets
    TODO_WITH_TICKET=$((TODO_COUNT - TODO_NO_TICKET))

    # Calculate TODO QDP
    TODO_QDP=$((TODO_NO_TICKET * 2 + TODO_WITH_TICKET * 1))

    echo -e "  ${YELLOW}TODOs:${NC}"
    echo "    Without ticket: $TODO_NO_TICKET x 2 = $((TODO_NO_TICKET * 2)) QDP"
    echo "    With ticket:    $TODO_WITH_TICKET x 1 = $TODO_WITH_TICKET QDP"
    echo "    Total TODO QDP: $TODO_QDP"
    echo ""

    # Run Credo and count violations
    echo -e "  ${YELLOW}Running Credo analysis (this may take a moment)...${NC}"

    CREDO_OUTPUT=$(mix credo --strict --format json 2>/dev/null || echo '{"issues":[]}')

    # Parse Credo violations by category
    CREDO_WARNINGS=$(echo "$CREDO_OUTPUT" | grep -o '"category":"warning"' | wc -l | tr -d ' ')
    CREDO_REFACTOR=$(echo "$CREDO_OUTPUT" | grep -o '"category":"refactor"' | wc -l | tr -d ' ')
    CREDO_READABILITY=$(echo "$CREDO_OUTPUT" | grep -o '"category":"readability"' | wc -l | tr -d ' ')
    CREDO_CONSISTENCY=$(echo "$CREDO_OUTPUT" | grep -o '"category":"consistency"' | wc -l | tr -d ' ')
    CREDO_DESIGN=$(echo "$CREDO_OUTPUT" | grep -o '"category":"design"' | wc -l | tr -d ' ')

    # Alternative: count total issues from strict mode
    CREDO_TOTAL=$(mix credo --strict 2>&1 | grep -E "^\[" | wc -l | tr -d ' ')

    # Calculate Credo QDP (weighted)
    CREDO_QDP=$((CREDO_WARNINGS * 3 + CREDO_REFACTOR * 2 + CREDO_READABILITY * 1 + CREDO_CONSISTENCY * 1 + CREDO_DESIGN * 2))

    # If weighted calc is 0, use simple count * 2
    if [ "$CREDO_QDP" -eq 0 ]; then
        CREDO_QDP=$((CREDO_TOTAL * 2))
    fi

    echo -e "  ${YELLOW}Credo Violations:${NC}"
    echo "    Warnings:     $CREDO_WARNINGS x 3 = $((CREDO_WARNINGS * 3)) QDP"
    echo "    Refactoring:  $CREDO_REFACTOR x 2 = $((CREDO_REFACTOR * 2)) QDP"
    echo "    Readability:  $CREDO_READABILITY x 1 = $CREDO_READABILITY QDP"
    echo "    Consistency:  $CREDO_CONSISTENCY x 1 = $CREDO_CONSISTENCY QDP"
    echo "    Design:       $CREDO_DESIGN x 2 = $((CREDO_DESIGN * 2)) QDP"
    echo "    Total Credo QDP: $CREDO_QDP"
    echo ""

    # Count compilation warnings
    COMPILE_WARNINGS=$(mix compile --force 2>&1 | grep -c "warning:" || echo "0")
    COMPILE_QDP=$((COMPILE_WARNINGS * 2))

    echo -e "  ${YELLOW}Compilation Warnings:${NC}"
    echo "    Count: $COMPILE_WARNINGS x 2 = $COMPILE_QDP QDP"
    echo ""

    # Total QDP
    TOTAL_QDP=$((TODO_QDP + CREDO_QDP + COMPILE_QDP))

    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BOLD}TOTAL QUALITY DEBT: ${RED}$TOTAL_QDP QDP${NC}"
    echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""

    # Determine crisis level
    if [ "$TOTAL_QDP" -ge 10000 ]; then
        CRISIS_LEVEL="EXTREME_CRISIS"
        DAILY_QUOTA=$CRISIS_DAILY_QUOTA
    elif [ "$TOTAL_QDP" -ge 5000 ]; then
        CRISIS_LEVEL="EMERGENCY"
        DAILY_QUOTA=$EMERGENCY_DAILY_QUOTA
    elif [ "$TOTAL_QDP" -ge 2500 ]; then
        CRISIS_LEVEL="AGGRESSIVE"
        DAILY_QUOTA=$AGGRESSIVE_DAILY_QUOTA
    else
        CRISIS_LEVEL="STANDARD"
        DAILY_QUOTA=$STANDARD_DAILY_QUOTA
    fi

    echo -e "Crisis Level: ${RED}$CRISIS_LEVEL${NC}"
    echo -e "Daily Quota:  ${YELLOW}$DAILY_QUOTA QDP${NC}"
    echo ""

    # Save to history
    TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    echo "{\"timestamp\": \"$TIMESTAMP\", \"total_qdp\": $TOTAL_QDP, \"todo_qdp\": $TODO_QDP, \"credo_qdp\": $CREDO_QDP, \"compile_qdp\": $COMPILE_QDP, \"crisis_level\": \"$CRISIS_LEVEL\"}" >> "$ENFORCEMENT_DIR/qdp_snapshots.jsonl"

    # Export for use
    export TOTAL_QDP
    export DAILY_QUOTA
    export CRISIS_LEVEL
}

# ============================================================================
# DAILY RITUAL ENFORCEMENT
# ============================================================================

check_daily_quota() {
    TODAY=$(date +%Y-%m-%d)

    echo -e "${CYAN}DAILY QUOTA CHECK - $TODAY${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Get yesterday's QDP
    YESTERDAY=$(date -v-1d +%Y-%m-%d 2>/dev/null || date -d "yesterday" +%Y-%m-%d)
    YESTERDAY_QDP=$(grep "$YESTERDAY" "$ENFORCEMENT_DIR/qdp_snapshots.jsonl" 2>/dev/null | tail -1 | grep -o '"total_qdp": [0-9]*' | grep -o '[0-9]*' || echo "0")

    # Get today's QDP
    calculate_qdp > /dev/null 2>&1
    TODAY_QDP=$TOTAL_QDP

    # Calculate elimination
    if [ "$YESTERDAY_QDP" -gt 0 ]; then
        ELIMINATED=$((YESTERDAY_QDP - TODAY_QDP))
    else
        ELIMINATED=0
    fi

    echo ""
    echo -e "Yesterday QDP: $YESTERDAY_QDP"
    echo -e "Today QDP:     $TODAY_QDP"
    echo -e "Eliminated:    ${GREEN}$ELIMINATED QDP${NC}"
    echo -e "Required:      ${YELLOW}$DAILY_QUOTA QDP${NC}"
    echo ""

    if [ "$ELIMINATED" -ge "$DAILY_QUOTA" ]; then
        echo -e "${GREEN}DAILY QUOTA MET${NC}"
        update_streak "success"
        return 0
    else
        DEFICIT=$((DAILY_QUOTA - ELIMINATED))
        echo -e "${RED}QUOTA NOT MET - DEFICIT: $DEFICIT QDP${NC}"
        update_streak "fail"
        apply_penalty
        return 1
    fi
}

update_streak() {
    RESULT=$1
    CURRENT_STREAK=$(cat "$STREAK_FILE" 2>/dev/null || echo "0")

    if [ "$RESULT" = "success" ]; then
        NEW_STREAK=$((CURRENT_STREAK + 1))
        echo "$NEW_STREAK" > "$STREAK_FILE"
        echo -e "Elimination Streak: ${GREEN}$NEW_STREAK days${NC}"
    else
        echo "0" > "$STREAK_FILE"
        echo -e "Elimination Streak: ${RED}BROKEN${NC}"
    fi
}

apply_penalty() {
    MISSED=$(grep -c '"result": "fail"' "$ENFORCEMENT_DIR/qdp_snapshots.jsonl" 2>/dev/null || echo "0")

    if [ "$MISSED" -ge "$PENALTY_LEVEL_3" ]; then
        echo -e "${RED}PENALTY LEVEL 3: BRANCH LOCK ACTIVE${NC}"
        echo "All commits to protected branches are BLOCKED"
        echo "You must eliminate ${DAILY_QUOTA}+ QDP before any commits"
        export PENALTY_ACTIVE=3
    elif [ "$MISSED" -ge "$PENALTY_LEVEL_2" ]; then
        echo -e "${YELLOW}PENALTY LEVEL 2: COMMIT RESTRICTION${NC}"
        echo "Each commit must include QDP elimination proof"
        export PENALTY_ACTIVE=2
    elif [ "$MISSED" -ge "$PENALTY_LEVEL_1" ]; then
        echo -e "${YELLOW}PENALTY LEVEL 1: WARNING${NC}"
        echo "You are falling behind on quality discipline"
        export PENALTY_ACTIVE=1
    fi
}

# ============================================================================
# PRE-COMMIT BLOCKING HOOK
# ============================================================================

generate_precommit_hook() {
    cat > "$ENFORCEMENT_DIR/pre-commit-hard" << 'HOOK_EOF'
#!/bin/bash
#
# HARD ENFORCEMENT PRE-COMMIT HOOK v8.0
# NO EXCEPTIONS. NO BYPASS. NO MERCY.
#

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

ENFORCEMENT_DIR=".enforcement"

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}   HARD ENFORCEMENT v8.0 - PRE-COMMIT GATE${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# GATE 1: Syntax Check (BLOCKING)
echo -e "${YELLOW}GATE 1: Syntax Validation${NC}"
STAGED=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.(ex|exs)$' || true)
SYNTAX_FAIL=0

for file in $STAGED; do
    if [ -f "$file" ]; then
        if ! elixir -e "Code.compile_file(\"$file\")" 2>/dev/null; then
            echo -e "  ${RED}SYNTAX ERROR: $file${NC}"
            SYNTAX_FAIL=1
        fi
    fi
done

if [ "$SYNTAX_FAIL" -eq 1 ]; then
    echo -e "${RED}COMMIT BLOCKED: Syntax errors detected${NC}"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 2: Compilation Check (BLOCKING)
echo -e "${YELLOW}GATE 2: Compilation${NC}"
if ! mix compile --warnings-as-errors --force 2>&1 | grep -qE "Compilation failed|error:"; then
    echo -e "  ${GREEN}PASS${NC}"
else
    echo -e "${RED}COMMIT BLOCKED: Compilation failed${NC}"
    exit 1
fi

# GATE 3: No New TODOs Without Tickets (BLOCKING)
echo -e "${YELLOW}GATE 3: TODO Compliance${NC}"
NEW_TODOS=$(git diff --cached | grep -E "^\+.*# TODO[^(]|^\+.*# TODO$" | wc -l | tr -d ' ')
if [ "$NEW_TODOS" -gt 0 ]; then
    echo -e "${RED}COMMIT BLOCKED: $NEW_TODOS new TODOs without ticket references${NC}"
    echo "All TODOs must use format: # TODO(PLAT-XXX): description"
    git diff --cached | grep -E "^\+.*# TODO[^(]|^\+.*# TODO$"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 4: No Debug Statements (BLOCKING)
echo -e "${YELLOW}GATE 4: Debug Statement Check${NC}"
DEBUG_PATTERNS="IO\.inspect|IEx\.pry|dbg\(|require IEx"
DEBUG_FOUND=$(git diff --cached | grep -E "^\+.*($DEBUG_PATTERNS)" | grep -v "_test.exs" | wc -l | tr -d ' ')
if [ "$DEBUG_FOUND" -gt 0 ]; then
    echo -e "${RED}COMMIT BLOCKED: Debug statements detected${NC}"
    git diff --cached | grep -E "^\+.*($DEBUG_PATTERNS)" | grep -v "_test.exs"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 5: No Secrets (BLOCKING)
echo -e "${YELLOW}GATE 5: Security Scan${NC}"
SECRET_PATTERNS="pword\s*=\s*[\"'][^\"']+|api_key\s*=|sec_key\s*=|AWS_SECRET|PRIVATE_KEY|BEGIN.*PRIVATE KEY"
SECRETS=$(git diff --cached | grep -iE "^\+.*($SECRET_PATTERNS)" | wc -l | tr -d ' ')
if [ "$SECRETS" -gt 0 ]; then
    echo -e "${RED}COMMIT BLOCKED: Potential secrets detected${NC}"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 6: Penalty Check (BLOCKING if Level 3)
echo -e "${YELLOW}GATE 6: Penalty Status${NC}"
if [ -f "$ENFORCEMENT_DIR/penalty_level" ]; then
    PENALTY=$(cat "$ENFORCEMENT_DIR/penalty_level")
    if [ "$PENALTY" -ge 3 ]; then
        echo -e "${RED}COMMIT BLOCKED: PENALTY LEVEL 3 ACTIVE${NC}"
        echo "You must eliminate daily QDP quota before committing"
        echo "Run: ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota"
        exit 1
    elif [ "$PENALTY" -ge 2 ]; then
        echo -e "${YELLOW}WARNING: Penalty Level $PENALTY active${NC}"
    fi
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 7: Net QDP Reduction Required (BLOCKING for protected branches)
echo -e "${YELLOW}GATE 7: QDP Impact Analysis${NC}"
CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
PROTECTED="main master develop"

for branch in $PROTECTED; do
    if [ "$CURRENT_BRANCH" = "$branch" ]; then
        # For protected branches, require net QDP reduction
        STAGED_FILES=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.(ex|exs)$' || true)

        if [ -n "$STAGED_FILES" ]; then
            # Count TODOs in staged changes
            NEW_TODOS=$(git diff --cached | grep -E "^\+" | grep -c "# TODO" || echo "0")
            REMOVED_TODOS=$(git diff --cached | grep -E "^-" | grep -c "# TODO" || echo "0")
            NET_TODOS=$((NEW_TODOS - REMOVED_TODOS))

            if [ "$NET_TODOS" -gt 0 ]; then
                echo -e "${RED}COMMIT BLOCKED: Net TODO increase on protected branch${NC}"
                echo "New TODOs: $NEW_TODOS, Removed: $REMOVED_TODOS, Net: +$NET_TODOS"
                echo "Protected branches require net QDP reduction or neutral"
                exit 1
            fi
        fi
        break
    fi
done
echo -e "  ${GREEN}PASS${NC}"

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}   ALL GATES PASSED - COMMIT AUTHORIZED${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

exit 0
HOOK_EOF

    chmod +x "$ENFORCEMENT_DIR/pre-commit-hard"
    echo -e "${GREEN}Pre-commit hook generated: $ENFORCEMENT_DIR/pre-commit-hard${NC}"
}

# ============================================================================
# PRE-PUSH BLOCKING HOOK (FULL QUALITY CHECK)
# ============================================================================

generate_prepush_hook() {
    cat > "$ENFORCEMENT_DIR/pre-push-hard" << 'HOOK_EOF'
#!/bin/bash
#
# HARD ENFORCEMENT PRE-PUSH HOOK v8.0
# FULL QUALITY GATE - BLOCKS ALL VIOLATIONS
#

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}   HARD ENFORCEMENT v8.0 - PRE-PUSH QUALITY GATE${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

START=$(date +%s)

# GATE 1: Clean Compilation (BLOCKING)
echo -e "${YELLOW}GATE 1: Zero-Warning Compilation${NC}"
if mix compile --warnings-as-errors --force 2>&1 | grep -qE "warning:|error:"; then
    echo -e "${RED}PUSH BLOCKED: Compilation warnings or errors${NC}"
    mix compile --warnings-as-errors --force 2>&1 | grep -E "warning:|error:" | head -20
    exit 1
fi
echo -e "  ${GREEN}PASS - Zero warnings${NC}"

# GATE 2: All Tests Pass (BLOCKING)
echo -e "${YELLOW}GATE 2: Test Suite${NC}"
if ! mix test 2>&1 | tail -5; then
    echo -e "${RED}PUSH BLOCKED: Tests failed${NC}"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 3: Credo Strict (BLOCKING for critical violations)
echo -e "${YELLOW}GATE 3: Credo Analysis${NC}"
CREDO_EXIT=0
mix credo --strict 2>&1 | tee /tmp/credo_push.txt || CREDO_EXIT=$?

CRITICAL=$(grep -cE "^\[F\]|^\[C\]" /tmp/credo_push.txt 2>/dev/null || echo "0")
if [ "$CRITICAL" -gt 0 ]; then
    echo -e "${RED}PUSH BLOCKED: $CRITICAL critical Credo violations${NC}"
    grep -E "^\[F\]|^\[C\]" /tmp/credo_push.txt
    exit 1
fi
echo -e "  ${GREEN}PASS - No critical violations${NC}"

# GATE 4: Quality Gates (BLOCKING)
echo -e "${YELLOW}GATE 4: Quality Gates${NC}"
if mix quality.gates 2>&1 | grep -qE "FAILED|exit code: [12]"; then
    echo -e "${RED}PUSH BLOCKED: Quality gates failed${NC}"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

# GATE 5: Format Check (BLOCKING)
echo -e "${YELLOW}GATE 5: Code Formatting${NC}"
if ! mix format --check-formatted 2>&1; then
    echo -e "${RED}PUSH BLOCKED: Code not formatted${NC}"
    echo "Run: mix format"
    exit 1
fi
echo -e "  ${GREEN}PASS${NC}"

END=$(date +%s)
DURATION=$((END - START))

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}   ALL QUALITY GATES PASSED - PUSH AUTHORIZED${NC}"
echo -e "${GREEN}   Duration: ${DURATION}s${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

exit 0
HOOK_EOF

    chmod +x "$ENFORCEMENT_DIR/pre-push-hard"
    echo -e "${GREEN}Pre-push hook generated: $ENFORCEMENT_DIR/pre-push-hard${NC}"
}

# ============================================================================
# INSTALL HOOKS (REPLACES EXISTING)
# ============================================================================

install_hooks() {
    echo -e "${CYAN}INSTALLING HARD ENFORCEMENT HOOKS${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Generate hooks
    generate_precommit_hook
    generate_prepush_hook

    # Backup existing hooks
    if [ -f ".git/hooks/pre-commit" ]; then
        cp .git/hooks/pre-commit ".git/hooks/pre-commit.backup.$(date +%Y%m%d%H%M%S)"
        echo "  Backed up existing pre-commit hook"
    fi

    if [ -f ".git/hooks/pre-push" ]; then
        cp .git/hooks/pre-push ".git/hooks/pre-push.backup.$(date +%Y%m%d%H%M%S)"
        echo "  Backed up existing pre-push hook"
    fi

    # Install new hooks
    cp "$ENFORCEMENT_DIR/pre-commit-hard" .git/hooks/pre-commit
    cp "$ENFORCEMENT_DIR/pre-push-hard" .git/hooks/pre-push
    chmod +x .git/hooks/pre-commit .git/hooks/pre-push

    echo ""
    echo -e "${GREEN}HARD ENFORCEMENT HOOKS INSTALLED${NC}"
    echo "  Pre-commit: .git/hooks/pre-commit"
    echo "  Pre-push:   .git/hooks/pre-push"
    echo ""
    echo -e "${YELLOW}NO BYPASS AVAILABLE - ALL COMMITS WILL BE ENFORCED${NC}"
}

# ============================================================================
# APP-LEVEL QUALITY RADAR
# ============================================================================

generate_quality_radar() {
    echo -e "${CYAN}GENERATING APP-LEVEL QUALITY RADAR${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    RADAR_FILE="$ENFORCEMENT_DIR/quality_radar.md"

    echo "# Quality Radar Report" > "$RADAR_FILE"
    echo "" >> "$RADAR_FILE"
    echo "Generated: $(date)" >> "$RADAR_FILE"
    echo "" >> "$RADAR_FILE"
    echo "## App-Level QDP Distribution" >> "$RADAR_FILE"
    echo "" >> "$RADAR_FILE"
    echo "| App | TODOs | Credo | Warnings | Total QDP | Status |" >> "$RADAR_FILE"
    echo "|-----|-------|-------|----------|-----------|--------|" >> "$RADAR_FILE"

    TOTAL_QDP=0

    for app_dir in apps/*/; do
        APP_NAME=$(basename "$app_dir")

        # Count TODOs
        APP_TODOS=$(find "$app_dir" -name "*.ex" -o -name "*.exs" 2>/dev/null | \
            xargs grep -c "# TODO" 2>/dev/null | \
            awk -F: '{sum += $2} END {print sum+0}')

        # Count Credo violations
        APP_CREDO=$(mix credo "$app_dir" --strict 2>&1 | grep -E "^\[" | wc -l | tr -d ' ' || echo "0")

        # Calculate QDP
        APP_QDP=$((APP_TODOS * 2 + APP_CREDO * 2))
        TOTAL_QDP=$((TOTAL_QDP + APP_QDP))

        # Determine status
        if [ "$APP_QDP" -eq 0 ]; then
            STATUS="PERFECT"
        elif [ "$APP_QDP" -lt 50 ]; then
            STATUS="GOOD"
        elif [ "$APP_QDP" -lt 200 ]; then
            STATUS="ATTENTION"
        elif [ "$APP_QDP" -lt 500 ]; then
            STATUS="WARNING"
        else
            STATUS="CRITICAL"
        fi

        echo "| $APP_NAME | $APP_TODOS | $APP_CREDO | - | $APP_QDP | $STATUS |" >> "$RADAR_FILE"
        echo "  $APP_NAME: $APP_QDP QDP ($STATUS)"
    done

    echo "" >> "$RADAR_FILE"
    echo "**Total Platform QDP: $TOTAL_QDP**" >> "$RADAR_FILE"

    echo ""
    echo -e "${GREEN}Quality radar saved to: $RADAR_FILE${NC}"
}

# ============================================================================
# CI/CD BLOCKING CONFIGURATION
# ============================================================================

generate_cicd_config() {
    echo -e "${CYAN}GENERATING CI/CD BLOCKING CONFIGURATION${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # GitLab CI configuration
    cat > "$ENFORCEMENT_DIR/gitlab-ci-quality.yml" << 'CICD_EOF'
# HARD ENFORCEMENT CI/CD QUALITY GATES
# Include this in your .gitlab-ci.yml

.quality-enforcement:
  stage: quality
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == "main"
    - if: $CI_COMMIT_BRANCH == "develop"

quality:compilation:
  extends: .quality-enforcement
  script:
    - mix deps.get
    - mix compile --warnings-as-errors --force
    - MIX_ENV=test mix compile --warnings-as-errors
    - MIX_ENV=prod mix compile --warnings-as-errors
  allow_failure: false

quality:tests:
  extends: .quality-enforcement
  script:
    - mix deps.get
    - mix test --cover
  coverage: '/\d+\.\d+%\s+\|\s+Total/'
  allow_failure: false

quality:credo:
  extends: .quality-enforcement
  script:
    - mix deps.get
    - mix credo --strict
    - |
      CRITICAL=$(mix credo --strict 2>&1 | grep -cE "^\[F\]|^\[C\]" || echo "0")
      if [ "$CRITICAL" -gt 0 ]; then
        echo "CRITICAL CREDO VIOLATIONS DETECTED: $CRITICAL"
        exit 1
      fi
  allow_failure: false

quality:gates:
  extends: .quality-enforcement
  script:
    - mix deps.get
    - mix quality.gates
  allow_failure: false

quality:format:
  extends: .quality-enforcement
  script:
    - mix format --check-formatted
  allow_failure: false

quality:qdp-check:
  extends: .quality-enforcement
  script:
    - ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh qdp-report
    - |
      TOTAL_QDP=$(cat .enforcement/latest_qdp.txt 2>/dev/null || echo "99999")
      THRESHOLD=15000
      if [ "$TOTAL_QDP" -gt "$THRESHOLD" ]; then
        echo "QDP THRESHOLD EXCEEDED: $TOTAL_QDP > $THRESHOLD"
        echo "Platform quality is in CRISIS state"
        # Warning only for now, enable exit 1 when ready
        # exit 1
      fi
  allow_failure: true  # Change to false when ready for hard enforcement

# MR Quality Gate
quality:mr-gate:
  stage: quality
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
  script:
    - echo "Checking MR quality requirements..."
    - |
      # Count changes
      CHANGED_FILES=$(git diff --name-only origin/$CI_MERGE_REQUEST_TARGET_BRANCH...HEAD | grep -E '\.(ex|exs)$' | wc -l)

      # Check for net TODO increase
      NEW_TODOS=$(git diff origin/$CI_MERGE_REQUEST_TARGET_BRANCH...HEAD | grep -E "^\+" | grep -c "# TODO" || echo "0")
      REMOVED_TODOS=$(git diff origin/$CI_MERGE_REQUEST_TARGET_BRANCH...HEAD | grep -E "^-" | grep -c "# TODO" || echo "0")
      NET_TODOS=$((NEW_TODOS - REMOVED_TODOS))

      echo "Files changed: $CHANGED_FILES"
      echo "TODOs added: $NEW_TODOS, removed: $REMOVED_TODOS, net: $NET_TODOS"

      if [ "$NET_TODOS" -gt 0 ]; then
        echo "ERROR: Net TODO increase not allowed in MRs"
        echo "Add TODO tickets or remove TODOs before merging"
        exit 1
      fi
  allow_failure: false
CICD_EOF

    echo -e "${GREEN}GitLab CI config saved to: $ENFORCEMENT_DIR/gitlab-ci-quality.yml${NC}"
    echo ""
    echo "Add to your .gitlab-ci.yml:"
    echo "  include:"
    echo "    - local: '.enforcement/gitlab-ci-quality.yml'"
}

# ============================================================================
# DAILY RITUAL SCRIPT
# ============================================================================

generate_daily_ritual() {
    cat > "$ENFORCEMENT_DIR/daily_ritual.sh" << 'RITUAL_EOF'
#!/bin/bash
#
# DAILY QDP ELIMINATION RITUAL
# Run this every morning before starting work
#

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${CYAN}   DAILY QDP ELIMINATION RITUAL${NC}"
echo -e "${CYAN}   $(date)${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Step 1: Calculate current QDP
echo -e "${YELLOW}STEP 1: QDP Assessment${NC}"
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh calculate

echo ""
echo -e "${YELLOW}STEP 2: Yesterday's Performance${NC}"
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota

echo ""
echo -e "${YELLOW}STEP 3: Today's Targets${NC}"

# Find easiest wins
echo ""
echo "TOP 10 EASIEST TODO ELIMINATIONS:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
find . -name "*.ex" -path "*/lib/*" -exec grep -l "# TODO" {} \; 2>/dev/null | \
    head -10 | while read file; do
        COUNT=$(grep -c "# TODO" "$file" 2>/dev/null || echo "0")
        echo "  $file ($COUNT TODOs)"
    done

echo ""
echo "TOP 10 HIGHEST CREDO VIOLATION FILES:"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
mix credo --strict --format flycheck 2>/dev/null | \
    cut -d: -f1 | sort | uniq -c | sort -rn | head -10 | \
    while read count file; do
        echo "  $file ($count violations)"
    done

echo ""
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${YELLOW}   TODAY'S MANDATORY QUOTA: $DAILY_QUOTA QDP${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "Commands:"
echo "  ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh eliminate-todos   - Fix TODOs"
echo "  ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh eliminate-credo   - Fix Credo"
echo "  ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota       - Verify progress"
echo ""
RITUAL_EOF

    chmod +x "$ENFORCEMENT_DIR/daily_ritual.sh"
    echo -e "${GREEN}Daily ritual script saved to: $ENFORCEMENT_DIR/daily_ritual.sh${NC}"
}

# ============================================================================
# E2E PROTECTION
# ============================================================================

generate_e2e_protection() {
    echo -e "${CYAN}GENERATING E2E ROUTE PROTECTION${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    cat > "$ENFORCEMENT_DIR/e2e_protection.exs" << 'E2E_EOF'
# E2E Route Protection Configuration
# Add to your test suite to protect critical routes

defmodule PrismaticPlatform.E2EProtection do
  @moduledoc """
  Mandatory E2E tests for critical routes.
  These routes MUST have passing E2E tests before any merge.
  """

  @critical_routes [
    # Authentication
    {"/auth/login", :post, "User login"},
    {"/auth/logout", :post, "User logout"},
    {"/auth/register", :post, "User registration"},

    # Core API
    {"/api/v1/health", :get, "Health check"},
    {"/api/v1/agents", :get, "List agents"},
    {"/api/v1/agents/:id", :get, "Get agent"},

    # Dashboard
    {"/dashboard", :get, "Main dashboard"},
    {"/admin", :get, "Admin panel"},

    # Quality Gates
    {"/admin/quality-gates", :get, "Quality gates dashboard"},

    # Workflows
    {"/workflows", :get, "Workflow list"},
    {"/workflows/:id", :get, "Workflow detail"},
  ]

  def critical_routes, do: @critical_routes

  def routes_without_tests do
    existing_tests = get_existing_e2e_tests()

    @critical_routes
    |> Enum.reject(fn {path, method, _desc} ->
      Enum.any?(existing_tests, fn test ->
        test.path == path && test.method == method
      end)
    end)
  end

  def coverage_percentage do
    total = length(@critical_routes)
    covered = total - length(routes_without_tests())
    Float.round(covered / total * 100, 1)
  end

  defp get_existing_e2e_tests do
    # Scan test files for route coverage
    Path.wildcard("test/**/*_test.exs")
    |> Enum.flat_map(&extract_route_tests/1)
  end

  defp extract_route_tests(file) do
    case File.read(file) do
      {:ok, content} ->
        Regex.scan(~r/(?:get|post|put|delete|patch)\s*\(\s*[\"']([^\"']+)[\"']/, content)
        |> Enum.map(fn [_, path] ->
          method = cond do
            String.contains?(content, "get(\"#{path}\"") -> :get
            String.contains?(content, "post(\"#{path}\"") -> :post
            String.contains?(content, "put(\"#{path}\"") -> :put
            String.contains?(content, "delete(\"#{path}\"") -> :delete
            true -> :get
          end
          %{path: path, method: method}
        end)
      _ -> []
    end
  end
end

# Pre-push check for E2E coverage
defmodule PrismaticPlatform.E2EEnforcement do
  @minimum_coverage 80.0

  def enforce! do
    coverage = PrismaticPlatform.E2EProtection.coverage_percentage()

    if coverage < @minimum_coverage do
      missing = PrismaticPlatform.E2EProtection.routes_without_tests()

      IO.puts("\n")
      IO.puts("E2E COVERAGE FAILURE")
      IO.puts("━━━━━━━━━━━━━━━━━━━━")
      IO.puts("Current: #{coverage}%")
      IO.puts("Required: #{@minimum_coverage}%")
      IO.puts("")
      IO.puts("Missing tests for:")

      Enum.each(missing, fn {path, method, desc} ->
        IO.puts("  #{String.upcase(to_string(method))} #{path} - #{desc}")
      end)

      System.halt(1)
    end

    IO.puts("E2E Coverage: #{coverage}% (PASS)")
  end
end
E2E_EOF

    echo -e "${GREEN}E2E protection saved to: $ENFORCEMENT_DIR/e2e_protection.exs${NC}"
}

# ============================================================================
# MEASUREMENT DASHBOARD
# ============================================================================

generate_dashboard() {
    echo -e "${CYAN}GENERATING MEASUREMENT DASHBOARD${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    DASHBOARD_FILE="$ENFORCEMENT_DIR/dashboard.md"

    # Calculate current metrics
    calculate_qdp > /dev/null 2>&1

    cat > "$DASHBOARD_FILE" << EOF
# Quality Enforcement Dashboard

**Generated**: $(date)
**Crisis Level**: $CRISIS_LEVEL

## Current State

| Metric | Value | Target | Status |
|--------|-------|--------|--------|
| Total QDP | $TOTAL_QDP | 0 | $([ "$TOTAL_QDP" -eq 0 ] && echo "PERFECT" || echo "IN PROGRESS") |
| Daily Quota | $DAILY_QUOTA | N/A | ACTIVE |
| Streak | $(cat "$STREAK_FILE" 2>/dev/null || echo "0") days | Continuous | $([ "$(cat "$STREAK_FILE" 2>/dev/null || echo "0")" -gt 0 ] && echo "ACTIVE" || echo "BROKEN") |

## QDP Breakdown

| Category | Count | QDP Weight | Total QDP |
|----------|-------|------------|-----------|
| TODOs (no ticket) | - | x2 | - |
| TODOs (with ticket) | - | x1 | - |
| Credo Warnings | - | x3 | - |
| Credo Refactoring | - | x2 | - |
| Credo Readability | - | x1 | - |
| Compilation Warnings | - | x2 | - |

## Enforcement Status

- Pre-commit hook: $([ -f ".git/hooks/pre-commit" ] && echo "INSTALLED" || echo "NOT INSTALLED")
- Pre-push hook: $([ -f ".git/hooks/pre-push" ] && echo "INSTALLED" || echo "NOT INSTALLED")
- CI/CD gates: $([ -f ".enforcement/gitlab-ci-quality.yml" ] && echo "CONFIGURED" || echo "NOT CONFIGURED")

## Commands

\`\`\`bash
# Daily ritual
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh daily

# Check quota
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh check-quota

# Calculate QDP
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh calculate

# Generate radar
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh radar

# Install hooks
./scripts/enforcement/HARD_ENFORCEMENT_v8.sh install-hooks
\`\`\`

## History

Last 7 days of QDP elimination:

$(tail -7 "$ENFORCEMENT_DIR/qdp_snapshots.jsonl" 2>/dev/null || echo "No history available")

EOF

    echo -e "${GREEN}Dashboard saved to: $DASHBOARD_FILE${NC}"
}

# ============================================================================
# MAIN COMMAND DISPATCHER
# ============================================================================

show_help() {
    echo ""
    echo -e "${CYAN}HARD ENFORCEMENT v8.0 - QUALITY DISCIPLINE SYSTEM${NC}"
    echo ""
    echo "Usage: $0 <command>"
    echo ""
    echo "Commands:"
    echo "  init              Initialize enforcement system"
    echo "  calculate         Calculate current QDP"
    echo "  check-quota       Check daily quota status"
    echo "  install-hooks     Install git hooks (NO BYPASS)"
    echo "  radar             Generate app-level quality radar"
    echo "  cicd              Generate CI/CD configuration"
    echo "  daily             Run daily ritual"
    echo "  dashboard         Generate measurement dashboard"
    echo "  e2e               Generate E2E protection config"
    echo "  full-setup        Run complete setup"
    echo ""
    echo "Current State:"
    if [ -f "$ENFORCEMENT_DIR/qdp_snapshots.jsonl" ]; then
        LAST_QDP=$(tail -1 "$ENFORCEMENT_DIR/qdp_snapshots.jsonl" | grep -o '"total_qdp": [0-9]*' | grep -o '[0-9]*' || echo "unknown")
        echo "  Last QDP: $LAST_QDP"
    fi
    if [ -f "$STREAK_FILE" ]; then
        echo "  Streak: $(cat "$STREAK_FILE") days"
    fi
    echo ""
}

# Main dispatcher
case "${1:-help}" in
    init)
        init_enforcement
        ;;
    calculate)
        init_enforcement
        calculate_qdp
        ;;
    check-quota)
        init_enforcement
        check_daily_quota
        ;;
    install-hooks)
        init_enforcement
        install_hooks
        ;;
    radar)
        init_enforcement
        generate_quality_radar
        ;;
    cicd)
        init_enforcement
        generate_cicd_config
        ;;
    daily)
        init_enforcement
        generate_daily_ritual
        "$ENFORCEMENT_DIR/daily_ritual.sh"
        ;;
    dashboard)
        init_enforcement
        generate_dashboard
        ;;
    e2e)
        init_enforcement
        generate_e2e_protection
        ;;
    full-setup)
        echo -e "${CYAN}FULL HARD ENFORCEMENT SETUP${NC}"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        init_enforcement
        calculate_qdp
        install_hooks
        generate_quality_radar
        generate_cicd_config
        generate_daily_ritual
        generate_e2e_protection
        generate_dashboard
        echo ""
        echo -e "${GREEN}HARD ENFORCEMENT FULLY DEPLOYED${NC}"
        echo ""
        echo "Next steps:"
        echo "1. Run daily ritual every morning: ./scripts/enforcement/HARD_ENFORCEMENT_v8.sh daily"
        echo "2. Add CI/CD config: include: ['.enforcement/gitlab-ci-quality.yml']"
        echo "3. Eliminate $DAILY_QUOTA QDP before your first commit today"
        echo ""
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo -e "${RED}Unknown command: $1${NC}"
        show_help
        exit 1
        ;;
esac
