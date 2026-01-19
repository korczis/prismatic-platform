#!/bin/bash

# Decision Layer V2 Testing Script
# Tests the feature flag behavior on staging

set -e

# Configuration
STAGING_URL="${1:-https://api.viral.expert}"
JWT_TOKEN="${2:-}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "========================================="
echo "Decision Layer V2 - Feature Flag Testing"
echo "========================================="
echo -e "Target: ${BLUE}${STAGING_URL}${NC}\n"

# Helper function to pretty print JSON
pretty_json() {
    echo "$1" | python3 -m json.tool 2>/dev/null || echo "$1"
}

# Test 1: Default behavior (should NOT include decision_layer)
echo -e "${YELLOW}Test 1: Default behavior (no flags)${NC}"
echo "----------------------------------------"

response=$(curl -s -X POST "${STAGING_URL}/api/v1/analyze_jwt?wait=false" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer ${JWT_TOKEN}" \
    -H "X-Workspace-ID: 00000000-0000-0000-0000-000000000000" \
    -d '{
        "content": "Testing Decision Layer V2 default behavior",
        "platform": "x"
    }')

if echo "$response" | grep -q '"decision_layer"'; then
    echo -e "${RED}✗ FAIL: decision_layer found (should be absent)${NC}"
    echo "Response:"
    pretty_json "$response"
    exit 1
else
    echo -e "${GREEN}✓ PASS: decision_layer not present (as expected)${NC}"
fi

# Test 2: With X-Decision-Layer: v2 header
echo -e "\n${YELLOW}Test 2: With X-Decision-Layer: v2 header${NC}"
echo "----------------------------------------"

# For testing, we'll need a mock completed analysis
# This would normally require a real JWT and workspace
echo "Note: This test requires a valid JWT token and completed analysis"
echo "To test manually:"
echo ""
echo "curl -X POST '${STAGING_URL}/api/v1/analyze_jwt?wait=true&timeout_ms=10000' \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -H 'Authorization: Bearer YOUR_JWT_TOKEN' \\"
echo "  -H 'X-Workspace-ID: YOUR_WORKSPACE_ID' \\"
echo -e "  ${BLUE}-H 'X-Decision-Layer: v2'${NC} \\"
echo "  -d '{\"content\": \"Test content for viral analysis\"}'"

# Test 3: Truth table for feature flag combinations
echo -e "\n${YELLOW}Test 3: Feature Flag Truth Table${NC}"
echo "----------------------------------------"
echo ""
echo "| Header | Env Var | Result          |"
echo "|--------|---------|-----------------|"
echo "| absent | 0 or unset | OFF (default) |"
echo "| v1     | 0 or unset | OFF          |"
echo "| v2     | 0 or unset | ${GREEN}ON${NC}           |"
echo "| absent | 1       | ${GREEN}ON${NC}           |"
echo "| v1     | 1       | OFF          |"
echo "| v2     | 1       | ${GREEN}ON${NC}           |"
echo "| v2     | 0       | ${GREEN}ON${NC} (header wins) |"

# Test 4: Sample Decision Layer output structure
echo -e "\n${YELLOW}Test 4: Expected Output Structure${NC}"
echo "----------------------------------------"
echo "When enabled, adds this field to response:"
echo ""
cat << 'EOF'
{
  ...existing fields...,
  "decision_layer": {
    "version": "v2",
    "interpretation": {
      "what_this_score_means": "Your content shows typical engagement baseline (52%) with moderate confidence.",
      "what_is_limiting_performance": [
        "Weak emotional contagion",
        "Platform algorithm timing",
        "Content saturation in topic"
      ],
      "what_you_can_realistically_improve": [
        "Add personal story or emotional hook",
        "Include shareable insight or surprising fact",
        "Improve opening hook and call-to-action"
      ],
      "recommended_next_action": {
        "action": "run_controlled_test",
        "reason": "Moderate signals suggest testing with limited audience first"
      },
      "confidence_and_limits": "Analysis confidence: 65%. Predictions are probabilistic indicators, not guarantees."
    }
  }
}
EOF

echo -e "\n${YELLOW}Test 5: Kill Switch Verification${NC}"
echo "----------------------------------------"

echo "To disable Decision Layer V2 immediately:"
echo "1. Stop sending X-Decision-Layer header (instant)"
echo "2. Or run: fly secrets unset DECISION_LAYER_V2 --app sparkline-staging"
echo ""
echo "Current environment status:"
fly secrets list --app sparkline-staging 2>/dev/null | grep DECISION_LAYER || echo "DECISION_LAYER_V2: not set (disabled)"

echo -e "\n${GREEN}=========================================${NC}"
echo -e "${GREEN}Testing Guide Complete${NC}"
echo -e "${GREEN}=========================================${NC}"

echo -e "\n${YELLOW}Swagger UI Testing:${NC}"
echo "1. Open: ${STAGING_URL}/api/swagger"
echo "2. Find: POST /api/v1/analyze_jwt"
echo "3. Click 'Try it out'"
echo "4. Add header: X-Decision-Layer: v2"
echo "5. Set wait=true for immediate results"
echo "6. Verify 'decision_layer' in response"

echo -e "\n${YELLOW}Manual cURL Test:${NC}"
cat << EOF
curl -X POST '${STAGING_URL}/api/v1/analyze_jwt?wait=true' \\
  -H 'Content-Type: application/json' \\
  -H 'Authorization: Bearer <YOUR_JWT>' \\
  -H 'X-Workspace-ID: <YOUR_WORKSPACE_ID>' \\
  -H 'X-Decision-Layer: v2' \\
  -d '{
    "content": "This is a test of viral content analysis with decision layer v2 enabled."
  }' | python3 -m json.tool
EOF

exit 0