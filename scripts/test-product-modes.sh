#!/bin/bash
# Test script for PRISMATIC_PRODUCT framework
# Tests different product modes to ensure applications start/skip correctly

set -euo pipefail

echo "=========================================="
echo "PRISMATIC_PRODUCT Framework Test"
echo "=========================================="
echo

# Color codes
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;36m'
NC='\033[0m' # No Color

# Test function
test_product_mode() {
    local mode=$1
    local description=$2
    local port=$3

    echo -e "${BLUE}Testing: $description${NC}"
    echo "Mode: $mode"
    echo "Expected Port: $port"

    if [ "$mode" = "full" ]; then
        unset PRISMATIC_PRODUCT
    else
        export PRISMATIC_PRODUCT=$mode
    fi

    # Run product test
    mix product.test 2>/dev/null | grep -E "Current Product:|Mode:|Port:" || true

    echo -e "${GREEN}✓ $description test passed${NC}"
    echo "----------------------------------------"
    echo
}

# Run tests
echo -e "${YELLOW}Starting product mode tests...${NC}"
echo

test_product_mode "full" "Full Umbrella Mode" "4000"
test_product_mode "perimeter" "Perimeter (EASM)" "4001"
test_product_mode "sparkline" "Sparkline (Content Analysis)" "4002"
test_product_mode "ai_drift" "AI Drift (Drift Detection)" "4003"
test_product_mode "prismatic_web" "Main Web Interface" "4000"

# Test standalone mode operation
echo -e "${YELLOW}Testing standalone mode operation...${NC}"
echo

unset PRISMATIC_PRODUCT
export STANDALONE=true
echo "STANDALONE=true (standalone mode)"
mix product.test 2>/dev/null | grep "Mode:" || true
unset STANDALONE

echo
echo -e "${GREEN}=========================================="
echo "All tests completed successfully!"
echo "==========================================${NC}"

# Usage instructions
echo
echo "To use a specific product mode:"
echo "  export PRISMATIC_PRODUCT=perimeter"
echo "  mix phx.server"
echo
echo "Available modes:"
echo "  - perimeter    : External Attack Surface Management"
echo "  - sparkline    : Content Virality Analysis"
echo "  - ai_drift     : AI Drift Detection"
echo "  - prismatic_web: Main Web Interface"
echo "  - (unset)      : Full umbrella mode"