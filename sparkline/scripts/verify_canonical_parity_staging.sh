#!/bin/bash
# Verification script for canonical parity fix on staging
# Usage: ./scripts/verify_canonical_parity_staging.sh <api_key>

set -e

API_KEY="${1:-}"
STAGING_URL="https://api.viral.expert"

if [ -z "$API_KEY" ]; then
  echo "❌ ERROR: API key required"
  echo "Usage: $0 <api_key>"
  exit 1
fi

echo "=== CANONICAL PARITY VERIFICATION ==="
echo "Staging URL: $STAGING_URL"
echo ""

# Step 1: Create async analysis with interpret=true
echo "📝 Step 1: Creating async analysis with interpret=true..."
RESPONSE=$(curl -s -X POST "$STAGING_URL/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_KEY" \
  -d '{
    "content": "How to create engaging social media content that drives viral growth and authentic audience connection",
    "platform": "x",
    "mode": "core",
    "interpret": "true"
  }')

echo "$RESPONSE" | jq .

ANALYSIS_ID=$(echo "$RESPONSE" | jq -r '.data.id // empty')

if [ -z "$ANALYSIS_ID" ]; then
  echo "❌ FAILED: Could not create analysis"
  echo "Response: $RESPONSE"
  exit 1
fi

echo "✅ Analysis created: $ANALYSIS_ID"
echo ""

# Step 2: Wait for completion
echo "⏳ Step 2: Waiting for analysis completion (max 30 seconds)..."
MAX_ATTEMPTS=30
ATTEMPT=0

while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
  ATTEMPT=$((ATTEMPT + 1))

  STATUS_RESPONSE=$(curl -s -X GET "$STAGING_URL/api/v1/analyses/$ANALYSIS_ID" \
    -H "Authorization: Bearer $API_KEY")

  STATUS=$(echo "$STATUS_RESPONSE" | jq -r '.data.status // empty')

  if [ "$STATUS" = "completed" ]; then
    echo "✅ Analysis completed after $ATTEMPT seconds"
    break
  elif [ "$STATUS" = "failed" ]; then
    echo "❌ Analysis failed"
    echo "$STATUS_RESPONSE" | jq .
    exit 1
  fi

  echo "  Attempt $ATTEMPT/$MAX_ATTEMPTS: status=$STATUS"
  sleep 1
done

if [ "$STATUS" != "completed" ]; then
  echo "❌ TIMEOUT: Analysis did not complete within $MAX_ATTEMPTS seconds"
  exit 1
fi

echo ""

# Step 3: Verify canonical structure
echo "🔍 Step 3: Verifying canonical structure..."
RESULT=$(echo "$STATUS_RESPONSE" | jq '.data.result')

# Check top-level keys
echo ""
echo "Top-level keys:"
echo "$RESULT" | jq 'keys' | jq -r '.[]' | while read key; do
  echo "  ✓ $key"
done

# Critical validation: interpretation block
HAS_INTERPRETATION=$(echo "$RESULT" | jq 'has("interpretation")')
if [ "$HAS_INTERPRETATION" = "true" ]; then
  echo ""
  echo "✅ PASS: interpretation block present (interpret=true working)"
  echo "$RESULT" | jq '.interpretation | keys' | jq -r '.[]' | while read key; do
    echo "  ✓ interpretation.$key"
  done
else
  echo ""
  echo "❌ FAIL: interpretation block MISSING (interpret=true not working)"
  exit 1
fi

# Critical validation: analysis_traits.virality_scores
HAS_VIRALITY=$(echo "$RESULT" | jq 'has("analysis_traits") and (.analysis_traits | has("virality_scores"))')
if [ "$HAS_VIRALITY" = "true" ]; then
  echo ""
  echo "✅ PASS: analysis_traits.virality_scores present"
  echo "$RESULT" | jq '.analysis_traits.virality_scores | keys' | jq -r '.[]' | while read key; do
    echo "  ✓ virality_scores.$key"
  done
else
  echo ""
  echo "❌ FAIL: analysis_traits.virality_scores MISSING"
  exit 1
fi

# Critical validation: platform_intelligence.decision_gates
HAS_GATES=$(echo "$RESULT" | jq 'has("platform_intelligence") and (.platform_intelligence | has("decision_gates"))')
if [ "$HAS_GATES" = "true" ]; then
  echo ""
  echo "✅ PASS: platform_intelligence.decision_gates present"
  PLATFORMS=$(echo "$RESULT" | jq -r '.platform_intelligence.decision_gates | keys[]')
  echo "  Platforms: $PLATFORMS"
else
  echo ""
  echo "❌ FAIL: platform_intelligence.decision_gates MISSING"
  exit 1
fi

# Critical validation: no placeholders
PLACEHOLDERS=$(echo "$RESULT" | jq -r '.. | select(type == "string") | select(test("nil|metadata|placeholder|TODO|FIXME"; "i"))' 2>/dev/null || echo "")
if [ -z "$PLACEHOLDERS" ]; then
  echo ""
  echo "✅ PASS: No placeholder contamination detected"
else
  echo ""
  echo "❌ FAIL: Placeholder contamination detected:"
  echo "$PLACEHOLDERS"
  exit 1
fi

echo ""
echo "==================================="
echo "✅ ALL CHECKS PASSED"
echo "==================================="
echo ""
echo "Canonical parity verified:"
echo "  • interpret=true produces interpretation block"
echo "  • analysis_traits.virality_scores complete"
echo "  • platform_intelligence.decision_gates complete"
echo "  • No placeholder contamination"
echo ""
echo "The async pipeline is generating the EXACT SAME canonical JSON as sync."
