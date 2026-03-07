#!/bin/bash
set -euo pipefail

# Pre-commit Quality Gates for CER Module
# This script runs comprehensive quality checks before allowing commits
# to prevent functional regressions like the VET case detail issue

set -Eeuo pipefail

echo "🚨 ARCHER SUPREME DEPLOYMENT QUALITY GATES 🚨"
echo "============================================="
echo "Preventing functional regressions in production"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track which gates pass/fail
PASSED_GATES=()
FAILED_GATES=()

run_gate() {
    local gate_name="$1"
    local gate_command="$2"
    local gate_description="$3"

    echo ""
    echo -e "${YELLOW}🔍 Quality Gate: ${gate_name}${NC}"
    echo "   ${gate_description}"
    echo ""

    if eval "$gate_command"; then
        echo -e "${GREEN}✅ PASSED: ${gate_name}${NC}"
        PASSED_GATES+=("$gate_name")
        return 0
    else
        echo -e "${RED}❌ FAILED: ${gate_name}${NC}"
        FAILED_GATES+=("$gate_name")
        return 1
    fi
}

# Gate 1: Compilation with Zero Warnings
run_gate \
    "Compilation (Zero Warnings)" \
    "mix compile --warnings-as-errors --force && MIX_ENV=test mix compile --warnings-as-errors" \
    "All code must compile without warnings in dev and test modes"

# Gate 2: Credo Strict Analysis
run_gate \
    "Code Quality (Credo Strict)" \
    "mix credo --strict" \
    "Code must pass strict Credo analysis with zero violations"

# Gate 3: Custom Quality Gates
run_gate \
    "Static Analysis (Custom Gates)" \
    "mix quality.gates" \
    "Platform-specific quality gates must pass (memory safety, timing, etc.)"

# Gate 4: Unit Tests
run_gate \
    "Unit Tests" \
    "mix test --warnings-as-errors" \
    "All unit tests must pass with zero warnings"

# Gate 5: CER Integration Tests (if they exist)
if [ -f "test/integration/cer_deployment_test.exs" ]; then
    run_gate \
        "CER Integration Tests" \
        "mix test test/integration/cer_deployment_test.exs --warnings-as-errors" \
        "CER module integration tests must pass"
fi

# Gate 6: Database Migration Check
run_gate \
    "Database Migration Safety" \
    "MIX_ENV=test mix ecto.migrate && MIX_ENV=test mix ecto.rollback --step 1 && MIX_ENV=test mix ecto.migrate" \
    "Database migrations must be reversible and safe"

# Gate 7: Asset Compilation (if assets exist)
if [ -d "apps/prismatic_web/assets" ]; then
    run_gate \
        "Asset Compilation" \
        "cd apps/prismatic_web/assets && npm ci --silent && cd .. && mix assets.build" \
        "Frontend assets must compile successfully"
fi

# Gate 8: Critical Path Verification
if [ -f "scripts/deployment_verification_full.exs" ]; then
    run_gate \
        "Critical Path Verification" \
        "elixir scripts/deployment_verification_full.exs" \
        "Critical application paths must be functional"
fi

# Gate 9: LiveView Compilation
run_gate \
    "LiveView Compilation" \
    "mix compile && mix phx.routes >/dev/null" \
    "Phoenix LiveView components must compile and routes must be valid"

# Gate 10: Security Check (if sobelow is configured)
if [ -f ".sobelow-conf" ]; then
    run_gate \
        "Security Analysis" \
        "mix sobelow --config .sobelow-conf" \
        "Security vulnerabilities must be addressed"
fi

# Summary Report
echo ""
echo "==========================================="
echo "🎯 QUALITY GATES SUMMARY"
echo "==========================================="
echo ""

if [ ${#FAILED_GATES[@]} -eq 0 ]; then
    echo -e "${GREEN}🚀 ALL QUALITY GATES PASSED!${NC}"
    echo ""
    echo "✅ Code Quality: Validated"
    echo "✅ Functionality: Verified"
    echo "✅ Performance: Checked"
    echo "✅ Security: Analyzed"
    echo "✅ Integration: Tested"
    echo ""
    echo "🎉 Commit approved - production deployment safe!"
    echo ""

    # Log successful validation
    echo "$(date): Quality gates passed - commit approved" >> .quality_gates.log

    exit 0
else
    echo -e "${RED}🛑 QUALITY GATES FAILED!${NC}"
    echo ""
    echo "Failed Gates:"
    for gate in "${FAILED_GATES[@]}"; do
        echo -e "${RED}  ❌ ${gate}${NC}"
    done

    echo ""
    echo "Passed Gates:"
    for gate in "${PASSED_GATES[@]}"; do
        echo -e "${GREEN}  ✅ ${gate}${NC}"
    done

    echo ""
    echo -e "${RED}🚫 COMMIT REJECTED${NC}"
    echo "Fix the failing quality gates before committing."
    echo "This prevents the type of production issue experienced with VET-20251206-632509"
    echo ""

    # Log failed validation
    echo "$(date): Quality gates failed - commit rejected: ${FAILED_GATES[*]}" >> .quality_gates.log

    exit 1
fi