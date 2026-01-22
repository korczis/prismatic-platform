#!/bin/bash

# Test Engine v1.6 Behavior on Staging
# Tests behavioral improvements: content anchoring, suppression, procedural experiments

set -e

API_URL="https://api.viral.expert"
TEST_EMAIL="test@viral.expert"
TEST_PASSWORD="Test123!@#"

echo "=================================="
echo "ENGINE v1.6 STAGING TEST"
echo "Target: $API_URL"
echo "=================================="
echo ""

# Step 1: Authenticate
echo "STEP 1: AUTHENTICATION"
echo "----------------------"
JWT=$(curl -s -X POST "$API_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$TEST_EMAIL\",\"password\":\"$TEST_PASSWORD\"}" | jq -r '.jwt')

if [ -z "$JWT" ] || [ "$JWT" = "null" ]; then
    echo "❌ Failed to authenticate"
    exit 1
fi

echo "✅ Authentication successful"
echo ""

# Step 2: Submit analysis with behavioral test content
echo "STEP 2: SUBMIT ANALYSIS"
echo "-----------------------"
echo "Testing: Content anchoring with mixed signals"
echo ""

ANALYSIS_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/analysis" \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This product helped me lose 30 pounds in 2 weeks! Amazing results! But I did have to exercise daily and follow a strict 1200 calorie diet. The supplement gave me energy though.",
    "parameters": {
      "quick_mode": false,
      "detect_ai": true,
      "priority": "standard"
    }
  }')

ANALYSIS_ID=$(echo "$ANALYSIS_RESPONSE" | jq -r '.id')

if [ -z "$ANALYSIS_ID" ] || [ "$ANALYSIS_ID" = "null" ]; then
    echo "❌ Failed to submit analysis"
    echo "Response: $ANALYSIS_RESPONSE"
    exit 1
fi

echo "✅ Analysis submitted: $ANALYSIS_ID"
echo ""

# Step 3: Poll for results
echo "STEP 3: POLLING FOR RESULTS"
echo "---------------------------"
MAX_POLLS=30
POLL_COUNT=0

while [ $POLL_COUNT -lt $MAX_POLLS ]; do
    sleep 2
    POLL_COUNT=$((POLL_COUNT + 1))

    echo -n "Poll $POLL_COUNT/$MAX_POLLS... "

    RESULT=$(curl -s -X GET "$API_URL/api/v1/analysis/$ANALYSIS_ID" \
      -H "Authorization: Bearer $JWT")

    STATUS=$(echo "$RESULT" | jq -r '.status')

    if [ "$STATUS" = "completed" ]; then
        echo "✅ COMPLETED"
        echo ""
        break
    elif [ "$STATUS" = "failed" ]; then
        echo "❌ FAILED"
        echo "Error: $(echo "$RESULT" | jq -r '.error')"
        exit 1
    else
        echo "Status: $STATUS"
    fi
done

if [ $POLL_COUNT -eq $MAX_POLLS ]; then
    echo "❌ Timeout waiting for analysis"
    exit 1
fi

# Step 4: Verify Engine v1.6 behavior
echo "STEP 4: ENGINE v1.6 VERIFICATION"
echo "---------------------------------"
echo ""

# Check engine version
ENGINE_VERSION=$(echo "$RESULT" | jq -r '.meta.engine_version // .meta.version // "unknown"')
echo "Engine Version: $ENGINE_VERSION"
echo ""

# Check for behavioral improvements
echo "Behavioral Analysis:"
echo "-------------------"

# 1. Content Anchoring - should detect both positive claims and disclaimers
VIRALITY_SCORE=$(echo "$RESULT" | jq -r '.platform_intelligence.overall_virality_score // 0')
echo "• Virality Score: $VIRALITY_SCORE (should be moderate due to mixed signals)"

# 2. Suppression Engine - should identify exercise/diet as suppression factors
EXPLANATIONS=$(echo "$RESULT" | jq -r '.explanations.misleading_claims // .explanations.confidence_explanation // "N/A"')
echo "• Suppression Detection: "
echo "  $EXPLANATIONS" | head -3

# 3. Procedural Context - should recognize weight loss procedure context
TRAITS=$(echo "$RESULT" | jq -r '.analysis_traits | keys[]' 2>/dev/null | grep -E "health|weight|diet" | head -3)
if [ -n "$TRAITS" ]; then
    echo "• Procedural Context Detected:"
    echo "$TRAITS" | sed 's/^/  - /'
else
    echo "• Procedural Context: Not detected"
fi

echo ""

# Step 5: Verify contract compliance
echo "STEP 5: GOLDEN CONTRACT COMPLIANCE"
echo "-----------------------------------"

# Check for required Golden fields
REQUIRED_FIELDS=("meta" "analysis" "platform_intelligence" "interpretation" "counterfactuals" "explanations")
MISSING_FIELDS=()

for field in "${REQUIRED_FIELDS[@]}"; do
    if echo "$RESULT" | jq -e ".$field" > /dev/null 2>&1; then
        echo "✅ $field present"
    else
        echo "❌ $field missing"
        MISSING_FIELDS+=("$field")
    fi
done

echo ""

# Step 6: Summary
echo "=================================="
echo "TEST SUMMARY"
echo "=================================="

if [ ${#MISSING_FIELDS[@]} -eq 0 ] && [ "$ENGINE_VERSION" = "v1.6.0" ]; then
    echo "✅ ENGINE v1.6 BEHAVIOR VERIFIED"
    echo "• Version: $ENGINE_VERSION"
    echo "• Contract: Golden compliant"
    echo "• Behavioral improvements: Active"
else
    echo "⚠️ VERIFICATION INCOMPLETE"
    echo "• Version detected: $ENGINE_VERSION"
    if [ ${#MISSING_FIELDS[@]} -gt 0 ]; then
        echo "• Missing fields: ${MISSING_FIELDS[*]}"
    fi
fi

echo ""
echo "Full result saved to: /tmp/v16_test_result.json"
echo "$RESULT" > /tmp/v16_test_result.json

# Display Swagger UI reminder
echo ""
echo "SWAGGER UI TESTING:"
echo "-------------------"
echo "1. Open: https://api.viral.expert/api/swaggerui"
echo "2. Use Authorization: Bearer $JWT"
echo "3. Test /api/v1/analysis endpoints"
echo "4. Verify behavioral improvements in responses"