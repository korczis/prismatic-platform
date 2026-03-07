#!/bin/bash
set -euo pipefail

# =============================================================================
# NAVIGATION LINKS VALIDATION SCRIPT
# =============================================================================
#
# This script validates all navigation links in the Prismatic platform
# to prevent regressions. Used in pre-commit hooks and CI/CD.
#
# Usage:
#   ./scripts/validate-navigation-links.sh [--fast|--full|--report-only]
#
# Options:
#   --fast        Quick validation (route resolution only)
#   --full        Full validation (includes LiveView tests)
#   --report-only Generate report without failing on errors
# =============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default mode
MODE="fast"
REPORT_ONLY=false

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --fast)
            MODE="fast"
            shift
            ;;
        --full)
            MODE="full"
            shift
            ;;
        --report-only)
            REPORT_ONLY=true
            shift
            ;;
        --help|-h)
            echo "Usage: $0 [--fast|--full|--report-only]"
            echo ""
            echo "Options:"
            echo "  --fast        Quick validation (route resolution only)"
            echo "  --full        Full validation (includes LiveView tests)"
            echo "  --report-only Generate report without failing on errors"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            exit 1
            ;;
    esac
done

echo -e "${BLUE}🔍 NAVIGATION LINKS VALIDATION${NC}"
echo -e "${BLUE}==============================${NC}"
echo "Mode: $MODE"
echo "Report Only: $REPORT_ONLY"
echo ""

# Check if we're in the right directory
if [[ ! -f "mix.exs" ]]; then
    echo -e "${RED}❌ Error: Must be run from project root directory${NC}"
    exit 1
fi

# Navigation links to validate
NAVIGATION_LINKS=(
    # MAIN
    "/home"
    "/dashboard"

    # INTELLIGENCE
    "/osint"
    "/osint/analyze"
    "/osint/cases"
    "/investigations"
    "/osint/reports"
    "/osint/graph"
    "/osint/toolbox"
    "/dd"
    "/dd/pipeline"

    # LEARNING
    "/academy"
    "/labs"
    "/glossary"

    # SECURITY
    "/perimeter"
    "/perimeter/assets"

    # PLATFORM
    "/agents"
    "/kernel"
    "/mcp"
    "/blackboard"
    "/analytics/dashboard"
    "/api"

    # TOOLS
    "/llm"
    "/prompts"

    # MONITORING
    "/health-dashboard"
    "/observability"
    "/telemetry/dashboard"

    # OPERATIONS
    "/ops/center"
    "/mycelial/dashboard"
    "/autoevolve"
    "/autoheal"

    # ADMIN
    "/system/health"
    "/adapters"
    "/kernel/routes"
    "/kernel/settings"
)

# Track results
SUCCESS_COUNT=0
FAILED_COUNT=0
FAILED_LINKS=()

echo "Testing ${#NAVIGATION_LINKS[@]} navigation links..."
echo ""

# Function to validate route exists in router
validate_route_exists() {
    local route=$1
    local router_file="apps/prismatic_web/lib/prismatic_web/router.ex"

    if [[ ! -f "$router_file" ]]; then
        echo "❌ Router file not found"
        return 1
    fi

    # Check if route is defined in router
    # Look for live, get, post, put, delete routes
    if grep -q "live \"$route\"" "$router_file" || \
       grep -q "get \"$route\"" "$router_file" || \
       grep -q "post \"$route\"" "$router_file" || \
       grep -q "put \"$route\"" "$router_file" || \
       grep -q "delete \"$route\"" "$router_file"; then
        return 0
    else
        return 1
    fi
}

# Function to test individual link
test_navigation_link() {
    local link=$1

    if [[ "$MODE" == "fast" ]]; then
        # Fast mode: just check route exists
        if validate_route_exists "$link"; then
            echo -e "  ✅ $link"
            ((SUCCESS_COUNT++))
        else
            echo -e "  ❌ $link (route not found)"
            ((FAILED_COUNT++))
            FAILED_LINKS+=("$link")
        fi
    else
        # Full mode: run actual test
        echo -e "  🔗 Testing $link..."
        if mix test apps/prismatic_web/test/prismatic_web/navigation/navigation_links_validation_test.exs \
           --include integration 2>/dev/null; then
            echo -e "  ✅ $link"
            ((SUCCESS_COUNT++))
        else
            echo -e "  ❌ $link (test failed)"
            ((FAILED_COUNT++))
            FAILED_LINKS+=("$link")
        fi
    fi
}

# Test each navigation link
for link in "${NAVIGATION_LINKS[@]}"; do
    test_navigation_link "$link"
done

# Report results
echo ""
echo -e "${BLUE}📊 VALIDATION RESULTS${NC}"
echo -e "${BLUE}===================${NC}"
echo -e "✅ Successful: ${GREEN}$SUCCESS_COUNT${NC}"
echo -e "❌ Failed: ${RED}$FAILED_COUNT${NC}"
echo -e "📈 Success Rate: $(( SUCCESS_COUNT * 100 / (SUCCESS_COUNT + FAILED_COUNT) ))%"

if [[ $FAILED_COUNT -gt 0 ]]; then
    echo ""
    echo -e "${RED}❌ FAILED NAVIGATION LINKS:${NC}"
    for failed_link in "${FAILED_LINKS[@]}"; do
        echo -e "  🔗 $failed_link"
    done
    echo ""
    echo -e "${YELLOW}💡 RECOMMENDED ACTIONS:${NC}"
    echo "1. Check router configuration for missing routes"
    echo "2. Verify LiveView modules exist and are properly implemented"
    echo "3. Run full test suite: mix test apps/prismatic_web/test/prismatic_web/navigation/"
    echo "4. Update sidebar navigation if routes have changed"
fi

echo ""

# Exit with appropriate code
if [[ $FAILED_COUNT -gt 0 && "$REPORT_ONLY" == "false" ]]; then
    echo -e "${RED}❌ Navigation validation failed with $FAILED_COUNT errors${NC}"
    exit 1
else
    echo -e "${GREEN}✅ Navigation validation completed${NC}"
    exit 0
fi