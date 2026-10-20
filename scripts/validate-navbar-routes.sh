#!/bin/bash
set -euo pipefail
#
# Navbar Route Validation Script
# Ensures all navbar navigation links point to existing LiveView routes
#
# Usage:
#   scripts/validate-navbar-routes.sh          # Check and report
#   scripts/validate-navbar-routes.sh --strict # Exit 1 on any violations
#
# Authority: AIAD Policy navbar-routing-integrity v1.0.0
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
NAVIGATION_FILE="$PROJECT_ROOT/apps/prismatic_web/lib/prismatic_web/components/navigation.ex"
ROUTER_FILE="$PROJECT_ROOT/apps/prismatic_web/lib/prismatic_web/router.ex"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

STRICT_MODE=false
VIOLATIONS=0

# Parse arguments
for arg in "$@"; do
    case $arg in
        --strict)
            STRICT_MODE=true
            shift
            ;;
        --help)
            echo "Usage: $0 [--strict] [--help]"
            echo ""
            echo "Validates that all navbar navigation links point to existing LiveView routes."
            echo ""
            echo "Options:"
            echo "  --strict    Exit with code 1 if violations found (for CI/pre-commit)"
            echo "  --help      Show this help message"
            exit 0
            ;;
    esac
done

echo -e "${BLUE}🔍 NAVBAR ROUTING INTEGRITY CHECK${NC}"
echo "=================================================="
echo "Policy: navbar-routing-integrity v1.0.0"
echo "Authority: ABSOLUTE SUPREME"
echo ""

# Check if required files exist
if [[ ! -f "$NAVIGATION_FILE" ]]; then
    echo -e "${RED}❌ ERROR: Navigation file not found: $NAVIGATION_FILE${NC}"
    exit 1
fi

if [[ ! -f "$ROUTER_FILE" ]]; then
    echo -e "${RED}❌ ERROR: Router file not found: $ROUTER_FILE${NC}"
    exit 1
fi

echo "📁 Navigation File: $NAVIGATION_FILE"
echo "📁 Router File: $ROUTER_FILE"
echo ""

# Extract the literal paths of navigation.ex links, in both the plain-string
# form navigate="/path" and the verified-route form navigate={~p"/path"}.
# Links built from a variable (navigate={item.href}) cannot be read statically.
echo -e "${BLUE}🔍 Extracting navigation links...${NC}"
# grep exits 1 when navigation.ex has no such link; under `set -e` + pipefail
# a bare assignment aborted here with exit 1, so the "no links" branch below
# was unreachable (GitLab #2109).
RAW_LINKS=$({ grep -oE 'navigate=("[^"]*"|\{~p"[^"]*"\})' "$NAVIGATION_FILE" || true; } \
    | sed -E 's/^navigate=(\{~p)?"//; s/"\}?$//' | sort -u)
# A path with an interpolation (~p"/cases/#{@id}") names a parameterised route
# and cannot be compared literally, so it is skipped and counted. A query
# string or fragment is not part of the route and is dropped.
INTERPOLATED_LINKS=$(awk 'index($0, "#{") > 0' <<< "$RAW_LINKS")
NAVBAR_LINKS=$(awk 'index($0, "#{") == 0 { sub(/[?#].*$/, ""); if ($0 != "") print }' \
    <<< "$RAW_LINKS" | sort -u)
if [[ -n "$INTERPOLATED_LINKS" ]]; then
    echo -e "${YELLOW}Skipped $(wc -l <<< "$INTERPOLATED_LINKS" | tr -d ' ') interpolated link(s):${NC}"
    while IFS= read -r link; do
        echo "  • $link"
    done <<< "$INTERPOLATED_LINKS"
fi

if [[ -z "$NAVBAR_LINKS" ]]; then
    echo -e "${YELLOW}⚠️  WARNING: No navigation links found in navigation.ex${NC}"
    # Zero extracted links means nothing was validated. Strict mode is a gate,
    # so it must not pass on an extractor that read nothing.
    if [[ "$STRICT_MODE" == "true" ]]; then
        echo -e "${RED}❌ FAILURE: strict mode validated 0 links${NC}"
        exit 1
    fi
    exit 0
fi

echo "Found navigation links:"
while IFS= read -r link; do
    echo "  • $link"
done <<< "$NAVBAR_LINKS"
echo ""

# Extract all live routes from router.ex
echo -e "${BLUE}🔍 Extracting LiveView routes...${NC}"

# Get routes from the router by running a Phoenix routes command
# Fall back to manual list if command fails
if command -v mix >/dev/null 2>&1 && [[ -d "$PROJECT_ROOT/apps/prismatic_web" ]]; then
    cd "$PROJECT_ROOT"
    PHOENIX_ROUTES=$(timeout 10s mix phx.routes 2>/dev/null | grep -E "live|LiveView" | awk '{print $2}' | sort -u 2>/dev/null || echo "")
fi

# Manual comprehensive route list (includes key routes we know exist)
# Note: Scoped routes (e.g. /hub/dashboard) must be listed explicitly
# because grep only finds the inner path (e.g. /dashboard) from the router
MANUAL_ROUTES=$(cat << 'EOF'
/
/dashboard
/hub/dashboard
/hub/health-dashboard
/hub/perimeter
/mcp
/ops/center
/dd
/osint
/labs
/login
/academy
/agents
EOF
)

# Also extract actual routes from router file as backup. Both call forms are
# read: `live "/path"` and the parenthesised `live("/path"` the router uses.
# `|| true` inside the group: grep exits 1 on a router without live routes,
# which under pipefail + `set -e` aborted the script here (#2109).
# The leading class keeps `live` a whole word (not the tail of `alive (`).
ROUTER_ROUTES=$({ grep -oE '(^|[^[:alnum:]_.])live[ (]"[^"]*"' "$ROUTER_FILE" || true; } \
    | sed -E 's/^.*live[ (]"//; s/"$//' | sort -u)

# Extract scoped routes (e.g. scope "/hub" -> live "/dashboard" = /hub/dashboard)
SCOPED_ROUTES=""
CURRENT_SCOPE=""
while IFS= read -r line; do
    # Detect scope declarations
    scope_match=$(echo "$line" | grep -o 'scope "/[^"]*"' | head -1 | sed 's/scope "//g' | sed 's/"//g' || true)
    if [[ -n "$scope_match" ]]; then
        CURRENT_SCOPE="$scope_match"
    fi
    # Detect live routes within a scope
    live_match=$(echo "$line" | grep -oE '(^|[^[:alnum:]_.])live[ (]"[^"]*"' | head -1 \
        | sed -E 's/^.*live[ (]"//; s/"$//' || true)
    if [[ -n "$live_match" && -n "$CURRENT_SCOPE" ]]; then
        SCOPED_ROUTES="$SCOPED_ROUTES
${CURRENT_SCOPE}${live_match}"
    fi
    # Reset scope on end block (simplified heuristic)
    if echo "$line" | grep -q "^  end$"; then
        CURRENT_SCOPE=""
    fi
done < "$ROUTER_FILE"

# Combine Phoenix routes, manual routes, router routes, and scoped routes
ALL_ROUTES=$(echo -e "$PHOENIX_ROUTES\n$MANUAL_ROUTES\n$ROUTER_ROUTES\n$SCOPED_ROUTES" | grep -v '^$' | sort -u)
LIVE_ROUTES="$ALL_ROUTES"

if [[ -z "$LIVE_ROUTES" ]]; then
    echo -e "${RED}❌ ERROR: No LiveView routes found in router.ex${NC}"
    exit 1
fi

echo "Found LiveView routes (sample):"
echo "$LIVE_ROUTES" | head -10 | while IFS= read -r route; do
    echo "  • $route"
done
echo "  ... (and $(echo "$LIVE_ROUTES" | wc -l | tr -d ' ') total routes)"
echo ""

# Validate each navbar link
echo -e "${BLUE}🔍 Validating navigation links against LiveView routes...${NC}"
echo ""

while IFS= read -r navbar_link; do
    # Skip empty lines
    [[ -z "$navbar_link" ]] && continue

    # Check if this exact route exists in LiveView routes
    if echo "$LIVE_ROUTES" | grep -Fxq "$navbar_link"; then
        echo -e "${GREEN}✅ $navbar_link${NC} → Valid LiveView route"
    else
        echo -e "${RED}❌ $navbar_link${NC} → NOT FOUND in LiveView routes"
        VIOLATIONS=$((VIOLATIONS + 1))

        # Try to find similar routes for suggestions
        # grep exits 1 when nothing is similar; under pipefail + `set -e` that
        # aborted the script at the first such violation, before the summary
        # that reports the violations (#2109).
        SIMILAR=$(echo "$LIVE_ROUTES" | { grep -i "$(basename "$navbar_link")" || true; } | head -3)
        if [[ -n "$SIMILAR" ]]; then
            echo -e "${YELLOW}   💡 Similar routes found:${NC}"
            while IFS= read -r similar_route; do
                [[ -n "$similar_route" ]] && echo "      • $similar_route"
            done <<< "$SIMILAR"
        fi
        echo ""
    fi
done <<< "$NAVBAR_LINKS"

echo ""
echo "=================================================="

# Summary
if [[ $VIOLATIONS -eq 0 ]]; then
    echo -e "${GREEN}✅ SUCCESS: All navbar links point to valid LiveView routes${NC}"
    echo -e "${GREEN}   Links validated: $(echo "$NAVBAR_LINKS" | wc -l | tr -d ' ')${NC}"
    echo -e "${GREEN}   Violations found: 0${NC}"
    exit 0
else
    echo -e "${RED}❌ FAILURE: Found $VIOLATIONS navbar routing violations${NC}"
    echo -e "${RED}   Links validated: $(echo "$NAVBAR_LINKS" | wc -l | tr -d ' ')${NC}"
    echo -e "${RED}   Violations found: $VIOLATIONS${NC}"
    echo ""
    echo -e "${YELLOW}🛠️  REQUIRED ACTIONS:${NC}"
    echo "1. Fix navbar links to point to existing LiveView routes"
    echo "2. Update navigation.ex with correct paths"
    echo "3. OR create missing LiveView routes if needed"
    echo "4. Run this script again to verify fixes"
    echo ""
    echo -e "${BLUE}ℹ️  Policy: navbar-routing-integrity v1.0.0${NC}"
    echo -e "${BLUE}   Authority: ABSOLUTE SUPREME${NC}"
    echo -e "${BLUE}   Enforcement: MANDATORY PRE-COMMIT BLOCK${NC}"

    if [[ "$STRICT_MODE" == "true" ]]; then
        exit 1
    else
        exit 0
    fi
fi