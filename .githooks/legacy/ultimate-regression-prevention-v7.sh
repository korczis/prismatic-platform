#!/bin/bash
set -euo pipefail
# ULTIMATE REGRESSION PREVENTION v7.0
# ARCHER SUPREME - ABSOLUTE ENFORCEMENT
# "TOHLE SE JIZ NESMI NIKDY STAT" - THIS MUST NEVER HAPPEN AGAIN
#
# Classification: COSMIC CLEARANCE - NUCLEAR ENFORCEMENT
# Authority: ARCHER SUPREME - Zero Exceptions
# Created: 2025-12-13

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# Symbols
SUCCESS="[OK]"
FAILURE="[FAIL]"
WARNING="[WARN]"
BLOCK="[BLOCK]"
CRITICAL="[!!!]"

echo -e "${PURPLE}=============================================================="
echo -e "     ULTIMATE REGRESSION PREVENTION v7.0"
echo -e "     ARCHER SUPREME - NUCLEAR ENFORCEMENT"
echo -e "     'TOHLE SE JIZ NESMI NIKDY STAT'"
echo -e "==============================================================${NC}"
echo ""

ERRORS=0
WARNINGS=0
START_TIME=$(date +%s)

log_success() {
    echo -e "${GREEN}${SUCCESS}${NC} $1"
}

log_error() {
    echo -e "${RED}${FAILURE}${NC} $1"
    ERRORS=$((ERRORS + 1))
}

log_warning() {
    echo -e "${YELLOW}${WARNING}${NC} $1"
    WARNINGS=$((WARNINGS + 1))
}

log_critical() {
    echo -e "${RED}${CRITICAL}${NC} $1"
    ERRORS=$((ERRORS + 1))
}

log_block() {
    echo -e "${RED}${BLOCK}${NC} $1"
}

# ==============================================================================
# PHASE 1: MIGRATION VALIDATION (NEVER BLOCK STARTUP)
# ==============================================================================
echo -e "${CYAN}PHASE 1: MIGRATION VALIDATION${NC}"
echo "--------------------------------------------------------------"

# Check if any migration files are staged
STAGED_MIGRATIONS=$(git diff --cached --name-only | grep -E 'priv/repo/migrations/.*\.exs$' || true)

if [ -n "$STAGED_MIGRATIONS" ]; then
    echo "  Staged migrations detected:"
    echo "$STAGED_MIGRATIONS" | while read file; do
        echo "    - $file"
    done

    # Validate migration syntax
    echo "  Validating migration syntax..."
    for migration in $STAGED_MIGRATIONS; do
        if [ -f "$migration" ]; then
            # Check for common migration errors
            if grep -q "def change" "$migration"; then
                # Check reversibility
                if grep -qE "execute\s*\(" "$migration" && ! grep -q "def down" "$migration"; then
                    log_warning "Migration $migration uses execute without explicit down function"
                fi
            fi

            # Check for dangerous patterns
            if grep -qE "drop\s+table|drop\s+index|drop\s+constraint" "$migration"; then
                log_warning "Migration $migration contains destructive operations - verify manually"
            fi
        fi
    done

    # Try to compile migrations with zero-warning enforcement
    if mix compile --warnings-as-errors --force 2>&1 | grep -q "error"; then
        log_error "Migration compilation failed - fix before commit"
    else
        log_success "Migration syntax validated (--warnings-as-errors --force)"
    fi
else
    log_success "No staged migrations (skipping migration validation)"
fi

# Check migration status (must be up to date)
echo "  Checking migration status..."
if command -v mix >/dev/null 2>&1; then
    PENDING_MIGRATIONS=$(mix ecto.migrations 2>/dev/null | grep -c "down" || echo "0")
    if [ "$PENDING_MIGRATIONS" != "0" ]; then
        log_warning "$PENDING_MIGRATIONS pending migrations - run 'mix ecto.migrate' before deploying"
    else
        log_success "All migrations applied"
    fi
fi

echo ""

# ==============================================================================
# PHASE 2: MCP SERVER STABILITY (NEVER CASCADE FAILURES)
# ==============================================================================
echo -e "${CYAN}PHASE 2: MCP SERVER STABILITY${NC}"
echo "--------------------------------------------------------------"

# Check for MCP-related changes
STAGED_MCP=$(git diff --cached --name-only | grep -E '(mcp|blackboard)' || true)

if [ -n "$STAGED_MCP" ]; then
    echo "  MCP-related files staged:"
    echo "$STAGED_MCP" | head -5 | while read file; do
        echo "    - $file"
    done
    [ "$(echo "$STAGED_MCP" | wc -l)" -gt 5 ] && echo "    ... and more"

    # Check for circuit breaker patterns in MCP code
    echo "  Validating circuit breaker patterns..."
    for file in $STAGED_MCP; do
        if [ -f "$file" ] && [[ "$file" == *.ex ]]; then
            # Check for GenServer.call without timeout
            if grep -qE "GenServer\.call\([^,]+\)" "$file" && ! grep -qE "GenServer\.call\([^,]+,[^,]+,[0-9]" "$file"; then
                # Check if file already has timeouts
                if ! grep -qE "GenServer\.call\([^,]+,\s*[^,]+,\s*[0-9]+" "$file"; then
                    log_warning "MCP file $file may have GenServer.call without timeout"
                fi
            fi

            # Check for proper error handling
            if grep -qE "def handle_call|def handle_cast" "$file"; then
                if ! grep -qE "try|rescue|catch|with\s+.*<-" "$file"; then
                    log_warning "MCP file $file may need error handling in callbacks"
                fi
            fi
        fi
    done

    # Verify circuit breaker presence in MCP modules
    MCP_MODULES=$(git diff --cached --name-only | grep -E 'apps/prismatic.*mcp.*\.ex$' || true)
    for module in $MCP_MODULES; do
        if [ -f "$module" ]; then
            if ! grep -qiE "circuit.*breaker|fallback|timeout" "$module"; then
                log_warning "MCP module $module may need circuit breaker/fallback patterns"
            fi
        fi
    done

    log_success "MCP stability patterns checked"
else
    log_success "No MCP changes (skipping MCP validation)"
fi

echo ""

# ==============================================================================
# PHASE 3: TELEMETRY PERFORMANCE (NEVER SLOW HANDLERS)
# ==============================================================================
echo -e "${CYAN}PHASE 3: TELEMETRY PERFORMANCE${NC}"
echo "--------------------------------------------------------------"

# Check for telemetry-related changes
STAGED_TELEMETRY=$(git diff --cached --name-only | grep -iE 'telemetry' || true)

if [ -n "$STAGED_TELEMETRY" ]; then
    echo "  Telemetry-related files staged:"
    echo "$STAGED_TELEMETRY" | head -3 | while read file; do
        echo "    - $file"
    done

    # Check for blocking operations in telemetry handlers
    for file in $STAGED_TELEMETRY; do
        if [ -f "$file" ] && [[ "$file" == *.ex ]]; then
            # Check for synchronous database operations
            if grep -qE "Repo\.(get|all|one|insert|update|delete)" "$file"; then
                if ! grep -qE "Task\.async|Task\.start|spawn" "$file"; then
                    log_error "Telemetry handler $file has blocking DB operations - use Task.start"
                fi
            fi

            # Check for HTTP calls
            if grep -qE "HTTPoison|Finch|Req\.(get|post)" "$file"; then
                if ! grep -qE "Task\.async|Task\.start|spawn" "$file"; then
                    log_error "Telemetry handler $file has blocking HTTP operations - use Task.start"
                fi
            fi

            # Check for Process.sleep
            if grep -q "Process\.sleep" "$file"; then
                log_error "Telemetry handler $file uses Process.sleep - NEVER block telemetry"
            fi
        fi
    done

    log_success "Telemetry performance patterns validated"
else
    log_success "No telemetry changes (skipping telemetry validation)"
fi

echo ""

# ==============================================================================
# PHASE 4: ZERO WARNINGS COMPILATION
# ==============================================================================
echo -e "${CYAN}PHASE 4: ZERO WARNINGS COMPILATION${NC}"
echo "--------------------------------------------------------------"

echo "  Compiling with --warnings-as-errors..."
COMPILE_OUTPUT=$(mix compile --warnings-as-errors --force 2>&1 || true)

if echo "$COMPILE_OUTPUT" | grep -qE "warning:|error:"; then
    WARNING_COUNT=$(echo "$COMPILE_OUTPUT" | grep -c "warning:" || echo "0")
    ERROR_COUNT=$(echo "$COMPILE_OUTPUT" | grep -c "error:" || echo "0")

    log_error "Compilation issues: $WARNING_COUNT warnings, $ERROR_COUNT errors"

    # Show first few warnings
    echo "  First issues found:"
    echo "$COMPILE_OUTPUT" | grep -E "warning:|error:" | head -5 | while read line; do
        echo "    $line"
    done
else
    log_success "Zero warnings compilation passed"
fi

echo ""

# ==============================================================================
# PHASE 5: CREDO STRICT VALIDATION
# ==============================================================================
echo -e "${CYAN}PHASE 5: CREDO STRICT VALIDATION${NC}"
echo "--------------------------------------------------------------"

echo "  Running Credo strict..."
CREDO_OUTPUT=$(mix credo --strict 2>&1 || true)
CREDO_ISSUES=$(echo "$CREDO_OUTPUT" | grep -cE "^\s+[A-Z]\)" || echo "0")

if [ "$CREDO_ISSUES" != "0" ]; then
    log_warning "Credo found $CREDO_ISSUES issues - review before commit"
    echo "  Run 'mix credo --strict' to see details"
else
    log_success "Credo strict validation passed"
fi

echo ""

# ==============================================================================
# PHASE 6: TEST SUITE VALIDATION
# ==============================================================================
echo -e "${CYAN}PHASE 6: TEST SUITE VALIDATION${NC}"
echo "--------------------------------------------------------------"

# Check if test files are staged
STAGED_TESTS=$(git diff --cached --name-only | grep -E '_test\.exs$' || true)
STAGED_CODE=$(git diff --cached --name-only | grep -E '\.ex$' | grep -v '_test\.exs$' || true)

if [ -n "$STAGED_CODE" ] || [ -n "$STAGED_TESTS" ]; then
    echo "  Running test suite..."

    # Run quick test check (seed based for determinism)
    TEST_OUTPUT=$(mix test --seed 12345 2>&1 || true)

    if echo "$TEST_OUTPUT" | grep -qE "failures|errors"; then
        FAILURE_COUNT=$(echo "$TEST_OUTPUT" | grep -oE "[0-9]+ failures?" | head -1 || echo "0")
        log_error "Test failures detected: $FAILURE_COUNT"
    else
        log_success "Test suite passed"
    fi
else
    log_success "No code changes (skipping test validation)"
fi

echo ""

# ==============================================================================
# PHASE 7: SELF-HEALING INFRASTRUCTURE CHECK
# ==============================================================================
echo -e "${CYAN}PHASE 7: SELF-HEALING INFRASTRUCTURE${NC}"
echo "--------------------------------------------------------------"

# Check if healing modules are properly configured
HEALING_MODULES=$(find apps/prismatic*/lib -name "*.ex" -exec grep -l "defmodule.*Healing" {} \; 2>/dev/null | wc -l || echo "0")
CIRCUIT_BREAKERS=$(find apps -name "*.ex" -exec grep -l "circuit_breaker\|CircuitBreaker" {} \; 2>/dev/null | wc -l || echo "0")

echo "  Healing infrastructure status:"
echo "    - Healing modules: $HEALING_MODULES"
echo "    - Circuit breakers: $CIRCUIT_BREAKERS"

if [ "$HEALING_MODULES" -lt 5 ]; then
    log_warning "Low healing module count - consider adding more self-healing"
fi

if [ "$CIRCUIT_BREAKERS" -lt 10 ]; then
    log_warning "Low circuit breaker count - critical services need protection"
fi

log_success "Self-healing infrastructure checked"

echo ""

# ==============================================================================
# PHASE 8: QUALITY GATES
# ==============================================================================
echo -e "${CYAN}PHASE 8: QUALITY GATES${NC}"
echo "--------------------------------------------------------------"

echo "  Running quality gates..."
if mix quality.gates 2>&1 | grep -qE "FAIL|BLOCKED"; then
    log_error "Quality gates failed - run 'mix quality.gates' for details"
else
    log_success "Quality gates passed"
fi

echo ""

# ==============================================================================
# SUMMARY
# ==============================================================================
DURATION=$(($(date +%s) - START_TIME))

echo -e "${PURPLE}==============================================================${NC}"
echo -e "${PURPLE}     REGRESSION PREVENTION SUMMARY${NC}"
echo -e "${PURPLE}==============================================================${NC}"
echo ""
echo "  Duration: ${DURATION}s"
echo "  Errors: $ERRORS"
echo "  Warnings: $WARNINGS"
echo ""

if [ $ERRORS -gt 0 ]; then
    echo -e "${RED}${BLOCK} COMMIT BLOCKED${NC}"
    echo -e "${RED}$ERRORS critical issues must be resolved${NC}"
    echo ""
    echo "Fix the issues above and retry your commit."
    echo ""
    echo -e "${YELLOW}If this is an emergency and you MUST bypass:${NC}"
    echo -e "${YELLOW}  git commit --no-verify -m 'your message'${NC}"
    echo -e "${RED}  (This will be logged and reviewed)${NC}"
    exit 1
elif [ $WARNINGS -gt 0 ]; then
    echo -e "${YELLOW}${WARNING} COMMIT AUTHORIZED WITH WARNINGS${NC}"
    echo -e "${YELLOW}$WARNINGS warnings should be addressed soon${NC}"
    echo ""
    echo "Proceeding with commit..."
    exit 0
else
    echo -e "${GREEN}${SUCCESS} COMMIT AUTHORIZED${NC}"
    echo -e "${GREEN}All regression prevention checks passed${NC}"
    echo ""
    echo "'TOHLE SE JIZ NESMI NIKDY STAT' - ENFORCED"
    exit 0
fi
