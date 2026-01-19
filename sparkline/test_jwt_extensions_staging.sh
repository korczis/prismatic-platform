#!/bin/bash

# Test JWT endpoint for extensions.decision_layer on staging
# This script validates that DecisionLayerV2 is now properly integrated

STAGING_URL="https://prismatic-staging.fly.dev"
echo "🎯 TESTING EXTENSIONS.DECISION_LAYER ON STAGING"
echo "=============================================="
echo ""

# First, get a test token (you'll need to replace this with a valid JWT)
echo "ℹ️  Note: You need to set STAGING_JWT_TOKEN environment variable"
echo "   Get it from: https://prismatic-staging.fly.dev/login"
echo ""

if [ -z "$STAGING_JWT_TOKEN" ]; then
    echo "❌ ERROR: STAGING_JWT_TOKEN not set"
    echo "Please set: export STAGING_JWT_TOKEN='***REMOVED***'"
    exit 1
fi

if [ -z "$STAGING_WORKSPACE_ID" ]; then
    echo "⚠️  WARNING: STAGING_WORKSPACE_ID not set, using test UUID"
    STAGING_WORKSPACE_ID="00000000-0000-0000-0000-000000000000"
fi

echo "📋 Test Configuration:"
echo "  - URL: $STAGING_URL"
echo "  - Workspace: $STAGING_WORKSPACE_ID"
echo "  - Token: ${STAGING_JWT_TOKEN:0:20}..."
echo ""

# Test 1: Check default behavior (should include decision_layer on staging)
echo "TEST 1: Default behavior on staging (should include decision_layer)"
echo "--------------------------------------------------------------------"
response=$(curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt?wait=true&timeout_ms=5000" \
    -H "Authorization: Bearer $STAGING_JWT_TOKEN" \
    -H "X-Workspace-ID: $STAGING_WORKSPACE_ID" \
    -H "Content-Type: application/json" \
    -d '{
        "content": "This is amazing content that will go viral! Everyone needs to see this incredible breakthrough! 🚀"
    }')

if echo "$response" | jq -e '.extensions.decision_layer' > /dev/null 2>&1; then
    echo "✅ SUCCESS: extensions.decision_layer found!"
    echo "Decision Layer Version: $(echo "$response" | jq -r '.extensions.decision_layer.version')"
    echo "Interpretation fields:"
    echo "$response" | jq '.extensions.decision_layer.interpretation | keys' 2>/dev/null
else
    echo "❌ FAIL: extensions.decision_layer not found"
    echo "Response structure:"
    echo "$response" | jq 'keys' 2>/dev/null
    echo ""
    echo "Extensions content:"
    echo "$response" | jq '.extensions' 2>/dev/null
fi
echo ""

# Test 2: Explicitly enable with header
echo "TEST 2: Explicitly enable with X-Decision-Layer: v2"
echo "----------------------------------------------------"
response2=$(curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt?wait=true&timeout_ms=5000" \
    -H "Authorization: Bearer $STAGING_JWT_TOKEN" \
    -H "X-Workspace-ID: $STAGING_WORKSPACE_ID" \
    -H "X-Decision-Layer: v2" \
    -H "Content-Type: application/json" \
    -d '{
        "content": "Check out this new product launch! Limited time offer!"
    }')

if echo "$response2" | jq -e '.extensions.decision_layer' > /dev/null 2>&1; then
    echo "✅ SUCCESS: extensions.decision_layer found with explicit header!"
    interpretation=$(echo "$response2" | jq '.extensions.decision_layer.interpretation.baseline_normalization' 2>/dev/null)
    echo "Sample interpretation: ${interpretation:0:100}..."
else
    echo "❌ FAIL: extensions.decision_layer not found even with header"
fi
echo ""

# Test 3: Explicitly disable with header
echo "TEST 3: Explicitly disable with X-Decision-Layer: off"
echo "------------------------------------------------------"
response3=$(curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt?wait=true&timeout_ms=5000" \
    -H "Authorization: Bearer $STAGING_JWT_TOKEN" \
    -H "X-Workspace-ID: $STAGING_WORKSPACE_ID" \
    -H "X-Decision-Layer: off" \
    -H "Content-Type: application/json" \
    -d '{
        "content": "Just a normal post"
    }')

if echo "$response3" | jq -e '.extensions.decision_layer' > /dev/null 2>&1; then
    echo "❌ FAIL: extensions.decision_layer found when it should be disabled!"
else
    echo "✅ SUCCESS: extensions.decision_layer correctly absent when disabled"
fi
echo ""

# Test 4: Check with image content (combined mode)
echo "TEST 4: Combined mode with image_url"
echo "-------------------------------------"
response4=$(curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt?wait=true&timeout_ms=5000" \
    -H "Authorization: Bearer $STAGING_JWT_TOKEN" \
    -H "X-Workspace-ID: $STAGING_WORKSPACE_ID" \
    -H "Content-Type: application/json" \
    -d '{
        "content": "Check out this amazing view!",
        "image_url": "https://images.unsplash.com/photo-1506905925346-21bda4d32df4"
    }')

if echo "$response4" | jq -e '.extensions.decision_layer' > /dev/null 2>&1; then
    echo "✅ SUCCESS: extensions.decision_layer works with vision content!"
    echo "Engagement decision:"
    echo "$response4" | jq '.extensions.decision_layer.engagement_decision' 2>/dev/null
else
    echo "❌ FAIL: extensions.decision_layer not found for vision content"
fi
echo ""

echo "=========================================="
echo "📊 SUMMARY OF TESTS"
echo "=========================================="
echo ""
echo "If all tests passed, DecisionLayerV2 integration is working correctly!"
echo "The extensions.decision_layer field provides semantic interpretation of analysis results."
echo ""
echo "Key fields in extensions.decision_layer:"
echo "  - version: 'v2'"
echo "  - interpretation.baseline_normalization"
echo "  - interpretation.primary_limiting_factors"
echo "  - interpretation.structured_improvements"
echo "  - engagement_decision.decision"
echo "  - engagement_decision.explanation"
echo ""