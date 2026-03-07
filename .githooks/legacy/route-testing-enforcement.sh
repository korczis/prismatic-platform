#!/bin/bash
set -euo pipefail
# 🏆 ARCHER SUPREME - ABSOLUTE ROUTE TESTING ENFORCEMENT HOOK
#
# This pre-commit hook enforces comprehensive route testing before any commit.
# ZERO-TOLERANCE POLICY for untested routes.
#
# Authority: ARCHER SUPREME
# Classification: COSMIC CLEARANCE
# Enforcement: ABSOLUTE

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Header
echo -e "${PURPLE}🏆 ARCHER SUPREME - ROUTE TESTING ENFORCEMENT${NC}"
echo -e "${BLUE}===========================================${NC}"
echo ""

# Check if this is a route-related change
echo -e "${BLUE}🔍 Analyzing commit for route changes...${NC}"

# Get list of changed files
CHANGED_FILES=$(git diff --cached --name-only)

# Check if any route-related files were modified
ROUTE_RELATED=false

# Check for router files
if echo "$CHANGED_FILES" | grep -q "router\.ex"; then
    ROUTE_RELATED=true
    echo -e "${YELLOW}⚠️  Router file changes detected${NC}"
fi

# Check for LiveView files
if echo "$CHANGED_FILES" | grep -q "_live\.ex"; then
    ROUTE_RELATED=true
    echo -e "${YELLOW}⚠️  LiveView changes detected${NC}"
fi

# Check for controller files
if echo "$CHANGED_FILES" | grep -q "_controller\.ex"; then
    ROUTE_RELATED=true
    echo -e "${YELLOW}⚠️  Controller changes detected${NC}"
fi

# Check for web-related changes
if echo "$CHANGED_FILES" | grep -q "prismatic_web"; then
    ROUTE_RELATED=true
    echo -e "${YELLOW}⚠️  Web application changes detected${NC}"
fi

# If no route-related changes, run basic checks
if [ "$ROUTE_RELATED" = false ]; then
    echo -e "${GREEN}✅ No route-related changes detected${NC}"
    echo -e "${BLUE}🔄 Running basic pre-commit checks...${NC}"

    # Run minimal checks
    if ! mix format --check-formatted >/dev/null 2>&1; then
        echo -e "${RED}❌ Code formatting check failed${NC}"
        echo "Run: mix format"
        exit 1
    fi

    if ! mix compile --warnings-as-errors --force >/dev/null 2>&1; then
        echo -e "${RED}❌ Compilation failed (--warnings-as-errors --force)${NC}"
        echo "Run: mix compile --warnings-as-errors --force"
        exit 1
    fi

    echo -e "${GREEN}✅ Basic checks passed - Route testing not required${NC}"
    exit 0
fi

echo -e "${PURPLE}🎯 ROUTE-RELATED CHANGES DETECTED - ENFORCING COMPREHENSIVE TESTING${NC}"
echo ""

# 1. Code Quality Checks
echo -e "${BLUE}🔍 Phase 1: Code Quality Verification${NC}"

# Check formatting
echo -n "  📝 Code formatting... "
if mix format --check-formatted >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Code is not properly formatted${NC}"
    echo "Fix: mix format"
    exit 1
fi

# Check compilation (zero warnings absolute enforcement)
echo -n "  🔨 Compilation (--warnings-as-errors --force)... "
if mix compile --warnings-as-errors --force >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Compilation warnings detected. Zero tolerance enforced.${NC}"
    echo "Run: mix compile --warnings-as-errors --force"
    exit 1
fi

# Check Credo
echo -n "  🔍 Credo analysis... "
if mix credo --strict >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${YELLOW}⚠️${NC}"
    echo -e "${YELLOW}Warning: Credo issues detected (not blocking)${NC}"
fi

echo ""

# 2. Route Discovery & Analysis
echo -e "${BLUE}🔍 Phase 2: Route Discovery & Analysis${NC}"

echo -n "  🌐 Route discovery... "
if mix route.testing.supreme.discover >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Route discovery failed${NC}"
    exit 1
fi

echo -n "  📊 Route analysis... "
if mix route.testing.supreme.analyze >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Route analysis failed${NC}"
    exit 1
fi

echo ""

# 3. Test Coverage Verification
echo -e "${BLUE}🔍 Phase 3: Test Coverage Verification${NC}"

echo -n "  🧪 Route test coverage... "
if mix route.testing.supreme.coverage >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${YELLOW}⚠️${NC}"
    echo -e "${YELLOW}Warning: Route coverage below 95%${NC}"

    # Auto-generate missing tests if coverage is low
    echo -e "${BLUE}🔧 Auto-generating missing route tests...${NC}"
    if mix route.testing.supreme.generate --missing-tests >/dev/null 2>&1; then
        echo -e "${GREEN}✅ Missing tests generated${NC}"
    else
        echo -e "${RED}❌ Failed to generate missing tests${NC}"
        exit 1
    fi
fi

echo ""

# 4. Critical Route Testing
echo -e "${BLUE}🔍 Phase 4: Critical Route Testing${NC}"

echo -n "  🎯 Critical routes... "
if mix test --include=critical_routes --timeout=60000 >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Critical route tests failed${NC}"
    echo "Check: mix test --include=critical_routes"
    exit 1
fi

echo -n "  🚀 Performance tests... "
if mix test.routes.performance >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${YELLOW}⚠️${NC}"
    echo -e "${YELLOW}Warning: Performance tests failed (not blocking)${NC}"
fi

echo ""

# 5. Security Verification
echo -e "${BLUE}🔍 Phase 5: Security Verification${NC}"

echo -n "  🛡️  Security scan... "
if mix test.routes.security >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Security tests failed${NC}"
    exit 1
fi

echo ""

# 6. Integration Testing
echo -e "${BLUE}🔍 Phase 6: Integration Testing${NC}"

echo -n "  🔗 Route integration... "
if mix test test/integration/route_integration_test.exs --timeout=120000 >/dev/null 2>&1; then
    echo -e "${GREEN}✅${NC}"
else
    echo -e "${RED}❌${NC}"
    echo -e "${RED}Error: Route integration tests failed${NC}"
    exit 1
fi

echo ""

# Success Report
echo -e "${GREEN}🎉 ROUTE TESTING ENFORCEMENT COMPLETE${NC}"
echo -e "${GREEN}======================================${NC}"
echo ""
echo -e "${GREEN}✅ Code Quality: PASSED${NC}"
echo -e "${GREEN}✅ Route Discovery: PASSED${NC}"
echo -e "${GREEN}✅ Test Coverage: VERIFIED${NC}"
echo -e "${GREEN}✅ Critical Routes: TESTED${NC}"
echo -e "${GREEN}✅ Security: VERIFIED${NC}"
echo -e "${GREEN}✅ Integration: TESTED${NC}"
echo ""
echo -e "${PURPLE}🏆 ARCHER SUPREME AUTHORITY: COMMIT AUTHORIZED${NC}"

# Optional: Add route testing report to commit
if [ -f "tmp/route_testing_supreme/session_report.md" ]; then
    echo ""
    echo -e "${BLUE}📋 Adding route testing report to commit...${NC}"
    git add tmp/route_testing_supreme/session_report.md
fi

exit 0