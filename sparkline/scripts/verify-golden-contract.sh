#!/bin/bash

# Golden Contract Verification Script
# Usage: ./verify-golden-contract.sh <environment> <jwt_token>
# Example: ./verify-golden-contract.sh staging $JWT_TOKEN

set -e

ENVIRONMENT=${1:-staging}
JWT_TOKEN=${2:-$JWT_TOKEN}

if [ -z "$JWT_TOKEN" ]; then
    echo "❌ Error: JWT_TOKEN is required"
    echo "Usage: $0 <environment> <jwt_token>"
    exit 1
fi

# Set API URL based on environment
if [ "$ENVIRONMENT" = "production" ]; then
    API_URL="https://sparkline.fly.dev"
elif [ "$ENVIRONMENT" = "staging" ]; then
    API_URL="https://api.viral.expert"
else
    API_URL="http://localhost:4000"
fi

echo "🔍 Golden Contract Verification for $ENVIRONMENT"
echo "   API URL: $API_URL"
echo ""

# Test 1: Extensions Shape Verification
echo "Test 1: Verifying extensions structure (no double-nesting)..."
EXTENSIONS_CHECK=$(curl -s -X POST "$API_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test extensions shape"}' | \
  jq -r '.extensions | {
    has_extensions: (. != null),
    is_map: (type == "object"),
    has_nested_extensions: (.extensions != null)
  }')

HAS_EXTENSIONS=$(echo "$EXTENSIONS_CHECK" | jq -r '.has_extensions')
IS_MAP=$(echo "$EXTENSIONS_CHECK" | jq -r '.is_map')
HAS_NESTED=$(echo "$EXTENSIONS_CHECK" | jq -r '.has_nested_extensions')

if [ "$HAS_EXTENSIONS" = "true" ] && [ "$IS_MAP" = "true" ] && [ "$HAS_NESTED" = "false" ]; then
    echo "✅ PASS: Extensions structure is correct"
else
    echo "❌ FAIL: Extensions structure issue detected"
    echo "   Result: $EXTENSIONS_CHECK"
fi
echo ""

# Test 2: Analysis Traits Golden Structure
echo "Test 2: Verifying analysis_traits Golden structure..."
TRAITS_CHECK=$(curl -s -X POST "$API_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test traits structure"}' | \
  jq -r '.analysis_traits | {
    has_status: (.status != null),
    has_method: (.method != null),
    has_insights: (.insights | type == "array"),
    has_trait_profile: (.trait_profile != null),
    has_virality_scores: (.virality_scores != null)
  }')

ALL_FIELDS_PRESENT=$(echo "$TRAITS_CHECK" | jq -r 'all(.; . == true)')

if [ "$ALL_FIELDS_PRESENT" = "true" ]; then
    echo "✅ PASS: analysis_traits has all Golden fields"
else
    echo "❌ FAIL: analysis_traits missing Golden fields"
    echo "   Result: $TRAITS_CHECK"
fi
echo ""

# Test 3: Virality Scores Completeness
echo "Test 3: Verifying virality_scores completeness..."
VIRALITY_CHECK=$(curl -s -X POST "$API_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test virality completeness"}' | \
  jq -r '.analysis_traits.virality_scores | {
    viral_potential: .viral_potential,
    has_subscores: (.subscores != null),
    has_modality_scores: (.modality_scores != null),
    modality_count: (.modality_scores | length),
    has_confidence: (.confidence != null)
  }')

MODALITY_COUNT=$(echo "$VIRALITY_CHECK" | jq -r '.modality_count')
HAS_SUBSCORES=$(echo "$VIRALITY_CHECK" | jq -r '.has_subscores')
HAS_MODALITY=$(echo "$VIRALITY_CHECK" | jq -r '.has_modality_scores')

if [ "$HAS_SUBSCORES" = "true" ] && [ "$HAS_MODALITY" = "true" ] && [ "$MODALITY_COUNT" -ge 20 ]; then
    echo "✅ PASS: virality_scores contains full structure ($MODALITY_COUNT modalities)"
else
    echo "❌ FAIL: virality_scores incomplete"
    echo "   Result: $VIRALITY_CHECK"
fi
echo ""

# Test 4: Counterfactuals Invariants
echo "Test 4: Verifying counterfactuals invariants..."
COUNTERFACTUALS_CHECK=$(curl -s -X POST "$API_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $JWT_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test counterfactuals"}' | \
  jq -r '{
    meta_total: .meta.counterfactuals_total,
    actual_all_count: (.counterfactuals_all | length),
    actual_subset_count: (.counterfactuals | length),
    invariant_met: (.meta.counterfactuals_total == (.counterfactuals_all | length))
  }')

INVARIANT_MET=$(echo "$COUNTERFACTUALS_CHECK" | jq -r '.invariant_met')

if [ "$INVARIANT_MET" = "true" ]; then
    echo "✅ PASS: Counterfactuals invariants maintained"
else
    echo "❌ FAIL: Counterfactuals invariants violated"
    echo "   Result: $COUNTERFACTUALS_CHECK"
fi
echo ""

# Summary
echo "========================================="
echo "GOLDEN CONTRACT VERIFICATION SUMMARY"
echo "========================================="

TOTAL_TESTS=4
PASSED_TESTS=0

[ "$HAS_EXTENSIONS" = "true" ] && [ "$IS_MAP" = "true" ] && [ "$HAS_NESTED" = "false" ] && PASSED_TESTS=$((PASSED_TESTS + 1))
[ "$ALL_FIELDS_PRESENT" = "true" ] && PASSED_TESTS=$((PASSED_TESTS + 1))
[ "$HAS_SUBSCORES" = "true" ] && [ "$HAS_MODALITY" = "true" ] && [ "$MODALITY_COUNT" -ge 20 ] && PASSED_TESTS=$((PASSED_TESTS + 1))
[ "$INVARIANT_MET" = "true" ] && PASSED_TESTS=$((PASSED_TESTS + 1))

echo "Tests Passed: $PASSED_TESTS / $TOTAL_TESTS"

if [ "$PASSED_TESTS" -eq "$TOTAL_TESTS" ]; then
    echo "✅ ALL TESTS PASSED - Golden Contract Compliant"
    exit 0
else
    echo "❌ FAILURES DETECTED - Not Golden Contract Compliant"
    exit 1
fi