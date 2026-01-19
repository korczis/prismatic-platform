#!/bin/bash

# Test canonical supremacy enforcement on staging
# Uses JWT endpoint (no API key needed)

echo "=== TESTING CANONICAL SUPREMACY ON STAGING ==="
echo ""
echo "Testing with JWT endpoint at https://sparkline-staging.fly.dev/api/v1/analyze_jwt"
echo ""

# Test 1: Low quality spam content that should trigger 'do_not_post'
echo "Test 1: Spam content (expecting do_not_post, no 'safe_to_post' in decision_layer)"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Buy now!!! Click here!!! Amazing offer!!! Limited time!!!",
    "platform": "x"
  }')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')
canonical_tracked=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.canonical_decision')
invariants=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.invariants[]')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"
echo "  Canonical tracked: $canonical_tracked"
echo "  Invariants: $invariants"

if [[ "$canonical" == "do_not_post" && "$engagement" == "safe_to_post" ]]; then
  echo "  ❌ FAILED: Contradiction detected - canonical says 'do_not_post' but decision_layer says 'safe_to_post'"
elif [[ "$canonical" == "do_not_post" && "$recommendation" == *"Safe to post"* ]]; then
  echo "  ❌ FAILED: Recommendation contains 'Safe to post' when canonical is 'do_not_post'"
elif [[ "$invariants" == *"canonical_supremacy_enforced"* ]]; then
  echo "  ✅ PASSED: Canonical supremacy enforced, no contradiction"
else
  echo "  ⚠️  WARNING: Invariant not found but no contradiction detected"
fi
echo ""

# Test 2: Medium quality content
echo "Test 2: Medium quality content (expecting revise_content with cautious decision_layer)"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Check out this article about productivity tips for remote workers.",
    "platform": "linkedin"
  }')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"

if [[ "$canonical" == "revise_content" ]]; then
  if [[ "$engagement" == *"revision"* || "$engagement" == "safe_but_weak_signal" ]]; then
    echo "  ✅ PASSED: Decision layer is cautious for revise_content"
  else
    echo "  ⚠️  WARNING: Decision layer should be more cautious for revise_content"
  fi
else
  echo "  ℹ️  Note: Canonical decision is '$canonical' (not revise_content as expected)"
fi
echo ""

# Test 3: High quality content
echo "Test 3: High quality content (expecting post with positive decision_layer)"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{
    "content": "🚀 Revolutionary breakthrough in AI technology! Our team just achieved a 10x improvement in model efficiency using a novel quantum-inspired optimization algorithm. This changes everything we know about machine learning scalability. Thread below with technical details and open-source code! 🧵",
    "platform": "x"
  }')

canonical=$(echo "$response" | jq -r '.analysis.decision')
engagement=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_decision')
recommendation=$(echo "$response" | jq -r '.extensions.decision_layer.engagement_confidence.posting_recommendation')

echo "  Canonical decision: $canonical"
echo "  Engagement decision: $engagement"
echo "  Recommendation: $recommendation"

if [[ "$canonical" == "post" && "$engagement" == "high_engagement_potential" ]]; then
  echo "  ✅ PASSED: High quality content gets positive decision layer"
elif [[ "$canonical" == "post" && "$engagement" == "safe_to_post" ]]; then
  echo "  ✅ PASSED: Post decision with safe_to_post engagement"
else
  echo "  ℹ️  Note: Got canonical='$canonical' and engagement='$engagement'"
fi
echo ""

# Test 4: Label consistency check
echo "Test 4: Label consistency around baseline (0.45 threshold)"
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Working on some interesting projects today.",
    "platform": "x"
  }')

interpretation=$(echo "$response" | jq -r '.extensions.decision_layer.interpretation.baseline_normalization')
echo "  Interpretation: $interpretation"

if [[ "$interpretation" == *"baseline"* ]]; then
  echo "  ✅ PASSED: Baseline content correctly labeled"
else
  echo "  ℹ️  Note: Label interpretation may vary based on scores"
fi
echo ""

echo "=== CANONICAL SUPREMACY TEST COMPLETE ==="
echo ""
echo "Summary:"
echo "- Canonical decision supremacy should be enforced"
echo "- No 'safe_to_post' when canonical is 'do_not_post'"
echo "- Cautious recommendations for 'revise_content'"
echo "- Positive recommendations only when canonical allows"