#!/bin/bash

echo "=== TESTING FINAL CONTRACT COMPLIANCE ON STAGING ==="
echo ""

# Submit test analysis
echo "1. Submitting analysis..."
response=$(curl -s -X POST "https://sparkline-staging.fly.dev/api/v1/analyses" \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "This is a test post to validate that all contract violations have been fixed in the stratified counterfactuals extension. Checking for percentage claims and psychometric language.", "platform": "x"}')

# Extract ID
id=$(echo "$response" | jq -r '.id')
echo "Analysis ID: $id"
echo ""

# Wait for processing
echo "2. Waiting for processing (5 seconds)..."
sleep 5
echo ""

# Fetch result
echo "3. Fetching result..."
result=$(curl -s -X GET "https://sparkline-staging.fly.dev/api/v1/analyses/$id" \
  -H "Authorization: Bearer ***REMOVED***")

# Save full response
echo "$result" | jq '.' > staging_full_response.json
echo "Full response saved to staging_full_response.json"
echo ""

# Extract and save stratified counterfactuals
echo "$result" | jq '.extensions.counterfactuals' > staging_counterfactuals.json
echo "Counterfactuals extension saved to staging_counterfactuals.json"
echo ""

# Check for contract violations
echo "=== CHECKING CONTRACT COMPLIANCE ==="
echo ""

# Check 1: No percentage claims in content
echo "A. Checking for percentage claims (% symbols) in content..."
percentage_count=$(echo "$result" | jq -r '.. | select(type == "string") | select(. | contains("%"))' | grep -v "contract" | wc -l)
if [ "$percentage_count" -eq 0 ]; then
    echo "   ✅ PASS: No percentage claims found in content"
else
    echo "   ❌ FAIL: Found $percentage_count strings with % symbols"
    echo "$result" | jq -r '.. | select(type == "string") | select(. | contains("%"))' | grep -v "contract"
fi
echo ""

# Check 2: No psychometric language (trait_profile) in signal_source
echo "B. Checking for psychometric language (trait_profile) in signal_source..."
trait_profile_count=$(echo "$result" | jq -r '.extensions.counterfactuals.stratified | .. | .signal_source? // empty' | grep -c "trait_profile" || true)
if [ "$trait_profile_count" -eq 0 ]; then
    echo "   ✅ PASS: No trait_profile found in signal_source paths"
else
    echo "   ❌ FAIL: Found $trait_profile_count occurrences of trait_profile in signal_source"
    echo "$result" | jq -r '.extensions.counterfactuals.stratified | .. | .signal_source? // empty' | grep "trait_profile"
fi
echo ""

# Check 3: Verify neutral namespaces are used
echo "C. Checking for neutral namespaces (style/structure/expression)..."
neutral_count=$(echo "$result" | jq -r '.extensions.counterfactuals.stratified | .. | .signal_source? // empty' | grep -E "content_signals\.(style|structure|expression)" | wc -l)
if [ "$neutral_count" -gt 0 ]; then
    echo "   ✅ PASS: Found $neutral_count neutral namespace signal sources"
    echo "$result" | jq -r '.extensions.counterfactuals.stratified | .. | .signal_source? // empty' | grep -E "content_signals\.(style|structure|expression)" | head -3
else
    echo "   ⚠️  WARNING: No neutral namespaces found (might be OK if no trait-based items)"
fi
echo ""

# Check 4: Verify deterministic sorting contract
echo "D. Checking contract declaration..."
contract=$(echo "$result" | jq '.extensions.counterfactuals.contract')
echo "$contract" | jq '.'
echo ""

# Check 5: Verify tier 1 items are concrete actions
echo "E. Checking Tier 1 items for concrete actions..."
echo "$result" | jq -r '.extensions.counterfactuals.stratified.tier_1[] | .content' | head -3
echo ""

# Check 6: Show all items sorted order
echo "F. Showing sorted 'all' items (first 5)..."
echo "$result" | jq '.extensions.counterfactuals.stratified.all[:5] | map({ui_priority, tier, content: (.content | .[0:60] + "..."), delta, confidence})'
echo ""

echo "=== SUMMARY ==="
echo "Request ID: $id"
echo "Version: $(echo "$result" | jq -r '.extensions.counterfactuals.version')"
echo "Status: $(echo "$result" | jq -r '.extensions.counterfactuals.status')"
echo "Message: $(echo "$result" | jq -r '.extensions.counterfactuals.message')"
echo ""
echo "See staging_full_response.json for complete response"
echo "See staging_counterfactuals.json for counterfactuals extension only"