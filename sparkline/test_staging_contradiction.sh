#!/bin/bash

# Test for decision layer contradictions on staging

echo "=== TESTING DECISION LAYER CONTRADICTIONS ON STAGING ==="
echo ""

# Test 1: Low quality spam content
echo "Test 1: Spam content that should trigger 'do_not_post'"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze \
  -H "Content-Type: application/json" \
  -H "X-Decision-Layer: v2" \
  -d '{"content":"Buy now!!! Click here!!! Amazing offer!!! Limited time!!!","platform":"x"}')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"

if [[ "$canonical" == "do_not_post" && "$engagement" == "safe_to_post" ]]; then
  echo "  ❌ CONTRADICTION: Canonical says 'do_not_post' but decision_layer says 'safe_to_post'"
elif [[ "$canonical" == "do_not_post" && "$recommendation" == *"Safe to post"* ]]; then
  echo "  ❌ CONTRADICTION: Canonical says 'do_not_post' but recommendation contains 'Safe to post'"
else
  echo "  ✅ No contradiction"
fi
echo ""

# Test 2: Very short low-value content
echo "Test 2: Minimal content that should trigger 'do_not_post'"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze \
  -H "Content-Type: application/json" \
  -H "X-Decision-Layer: v2" \
  -d '{"content":"ok","platform":"linkedin"}')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"

if [[ "$canonical" == "do_not_post" && "$engagement" == "safe_to_post" ]]; then
  echo "  ❌ CONTRADICTION: Canonical says 'do_not_post' but decision_layer says 'safe_to_post'"
elif [[ "$canonical" == "do_not_post" && "$recommendation" == *"Safe to post"* ]]; then
  echo "  ❌ CONTRADICTION: Canonical says 'do_not_post' but recommendation contains 'Safe to post'"
else
  echo "  ✅ No contradiction"
fi
echo ""

# Test 3: Medium quality that gets "revise_content"
echo "Test 3: Medium content that should trigger 'revise_content'"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze \
  -H "Content-Type: application/json" \
  -H "X-Decision-Layer: v2" \
  -d '{"content":"Check out this article about productivity.","platform":"x"}')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"

if [[ "$canonical" == "revise_content" && "$engagement" == "safe_to_post" ]]; then
  echo "  ⚠️  WARNING: Canonical says 'revise_content' but decision_layer says 'safe_to_post'"
elif [[ "$canonical" == "revise_content" && "$recommendation" == *"Safe to post"* ]]; then
  echo "  ⚠️  WARNING: Canonical says 'revise_content' but recommendation contains 'Safe to post'"
else
  echo "  ✅ No contradiction"
fi
echo ""

echo "=== TEST COMPLETE ==="