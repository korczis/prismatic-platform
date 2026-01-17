#!/bin/bash

echo "🎯 VERIFYING CANONICAL JSON PARITY FIX ON STAGING"
echo "=============================================="
echo "Commit: 919223f5b - Canonical detection fix deployed"
echo "Staging API: https://api.viral.expert"
echo ""

# Test POST /api/v1/analyze_jwt with wait=true (should return canonical)
echo "1. Testing POST /api/v1/analyze_jwt (canonical at root)..."
RESPONSE=$(curl -s -X POST https://api.viral.expert/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{"content": "This is amazing viral content for canonical test!", "platform": "x"}')

echo "Response structure:"
echo "$RESPONSE" | jq 'keys' 2>/dev/null || echo "Not valid JSON"

# Check for canonical fields at root
HAS_META=$(echo "$RESPONSE" | jq 'has("meta")' 2>/dev/null)
HAS_ANALYSIS=$(echo "$RESPONSE" | jq 'has("analysis")' 2>/dev/null)
HAS_ANALYSIS_TRAITS=$(echo "$RESPONSE" | jq 'has("analysis_traits")' 2>/dev/null)
HAS_PLATFORM_INTEL=$(echo "$RESPONSE" | jq 'has("platform_intelligence")' 2>/dev/null)

# Check for wrapper contamination
HAS_DATA=$(echo "$RESPONSE" | jq 'has("data")' 2>/dev/null)
HAS_RESULT=$(echo "$RESPONSE" | jq 'has("result")' 2>/dev/null)
HAS_ID=$(echo "$RESPONSE" | jq 'has("id")' 2>/dev/null)

echo ""
echo "✅ CANONICAL FIELDS AT ROOT:"
echo "   meta: $HAS_META"
echo "   analysis: $HAS_ANALYSIS"
echo "   analysis_traits: $HAS_ANALYSIS_TRAITS"
echo "   platform_intelligence: $HAS_PLATFORM_INTEL"

echo ""
echo "❌ WRAPPER CONTAMINATION CHECK:"
echo "   data: $HAS_DATA (should be false)"
echo "   result: $HAS_RESULT (should be false)"
echo "   id: $HAS_ID (should be false)"

echo ""
echo "🔍 DEEP FIELD ACCESS (LOVABLE REQUIREMENTS):"
# Test deep field access
VIRAL_POTENTIAL=$(echo "$RESPONSE" | jq '.analysis_traits.virality_scores.viral_potential // null' 2>/dev/null)
DECISION_GATES=$(echo "$RESPONSE" | jq '.platform_intelligence.decision_gates // null' 2>/dev/null)

echo "   analysis_traits.virality_scores.viral_potential: $VIRAL_POTENTIAL"
echo "   platform_intelligence.decision_gates present: $([ "$DECISION_GATES" != "null" ] && echo "true" || echo "false")"

echo ""
echo "📊 ENGINE VERSION CHECK:"
ENGINE_VERSION=$(echo "$RESPONSE" | jq -r '.meta.engine_version // "not found"' 2>/dev/null)
echo "   Engine version: $ENGINE_VERSION (expected: 1.3.0)"

echo ""
echo "=== SUMMARY ==="
if [[ "$HAS_META" == "true" && "$HAS_ANALYSIS" == "true" && "$HAS_ANALYSIS_TRAITS" == "true" && "$HAS_PLATFORM_INTEL" == "true" ]]; then
  echo "✅ SUCCESS: Canonical structure at root level"
else
  echo "❌ FAILURE: Missing canonical fields at root"
fi

if [[ "$HAS_DATA" == "false" && "$HAS_RESULT" == "false" && "$HAS_ID" == "false" ]]; then
  echo "✅ SUCCESS: No wrapper contamination"
else
  echo "❌ FAILURE: Wrapper contamination detected"
fi

if [[ "$VIRAL_POTENTIAL" != "null" && "$DECISION_GATES" != "null" ]]; then
  echo "✅ SUCCESS: Deep fields accessible for Lovable"
else
  echo "❌ FAILURE: Deep field access problems"
fi

if [[ "$ENGINE_VERSION" == "1.3.0" ]]; then
  echo "✅ SUCCESS: Engine version restored to 1.3.0"
else
  echo "⚠️  WARNING: Engine version is $ENGINE_VERSION (expected 1.3.0)"
fi

echo ""
echo "🎯 CANONICAL JSON PARITY FIX VERIFICATION COMPLETE"