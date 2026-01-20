#!/bin/bash

# Test Step 3.2 Polish changes on staging

echo "Testing Step 3.2 - Polish + Reputation Hardening on Staging"
echo "============================================================"

# Test 1: Version check
echo ""
echo "Test 1: Checking counterfactuals extension version..."
RESPONSE=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer test" \
  -d '{
    "content": "AI innovation accelerates: groundbreaking advances reshape technology!",
    "platforms": ["x"]
  }')

VERSION=$(echo "$RESPONSE" | jq -r '.extensions.counterfactuals.version' 2>/dev/null)
echo "Version: $VERSION"

if [ "$VERSION" = "v1.3" ]; then
  echo "✅ Version check passed (v1.3 - Polish phase)"
else
  echo "❌ Version check failed (expected v1.3, got $VERSION)"
fi

# Test 2: Check for neutral proxy mapping
echo ""
echo "Test 2: Checking Big Five traits are mapped to neutral proxies..."
TIER_2=$(echo "$RESPONSE" | jq -r '.extensions.counterfactuals.stratified.tier_2' 2>/dev/null)

# Check for forbidden Big Five terms
if echo "$TIER_2" | grep -q "neuroticism\|openness\|conscientiousness\|extraversion\|agreeableness"; then
  echo "❌ Found Big Five trait names in signals (should be neutral proxies)"
else
  echo "✅ No Big Five trait names found - using neutral proxies"
fi

# Test 3: Check semantic field naming
echo ""
echo "Test 3: Checking semantic field naming..."
GATE_ITEMS=$(echo "$TIER_2" | jq -r '.[] | select(.type == "platform_gate_optimization")' 2>/dev/null)

if echo "$GATE_ITEMS" | grep -q "near_miss_probability_threshold"; then
  echo "✅ Using semantic field name 'near_miss_probability_threshold'"
else
  echo "❌ Not using semantic field name (should be 'near_miss_probability_threshold')"
fi

# Test 4: Check actionable language
echo ""
echo "Test 4: Checking Tier 2 has fully actionable language..."
CONTENT=$(echo "$TIER_2" | jq -r '.[].content' 2>/dev/null | head -3)

# Check for concrete action words
if echo "$CONTENT" | grep -q "Add\|Include\|Use\|Create\|Replace\|Start with\|Example:"; then
  echo "✅ Tier 2 content has concrete actionable language"
  echo "Sample: $(echo "$CONTENT" | head -1)"
else
  echo "❌ Tier 2 content lacks concrete actionable language"
fi

# Test 5: UI Priority field check
echo ""
echo "Test 5: Checking UI priority field..."
ALL_ITEMS=$(echo "$RESPONSE" | jq -r '.extensions.counterfactuals.stratified.all' 2>/dev/null)
UI_PRIORITIES=$(echo "$ALL_ITEMS" | jq -r '.[].ui_priority' 2>/dev/null | sort -u)

if [ -n "$UI_PRIORITIES" ]; then
  echo "✅ UI priority fields present: $UI_PRIORITIES"
else
  echo "❌ UI priority fields missing"
fi

echo ""
echo "============================================================"
echo "Step 3.2 Testing Complete"