#!/bin/bash

# Test script for verifying decision_layer injection on staging
# This uses the sync endpoint (/api/v1/analyze) which supports direct testing

STAGING_URL="https://sparkline-staging.fly.dev"

echo "==================================="
echo "DECISION LAYER STAGING TEST"
echo "==================================="
echo ""

# Test 1: Text-only content
echo "TEST 1: Text-only analysis"
echo "------------------------"
RESPONSE=$(curl -s -X POST "$STAGING_URL/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -H "X-Client-Type: staging-test" \
  -d '{
    "content": "Neutral test: shipping a small update today.",
    "platform": "linkedin"
  }')

# Check if response is valid JSON
if echo "$RESPONSE" | python3 -m json.tool > /dev/null 2>&1; then
    echo "✓ Valid JSON response received"

    # Check for extensions.decision_layer
    echo "$RESPONSE" | python3 -c "
import json
import sys
data = json.loads(sys.stdin.read())

# Check for decision field
if 'analysis' in data and 'decision' in data['analysis']:
    print(f'✓ Decision: {data[\"analysis\"][\"decision\"]}')
else:
    print('✗ No decision field found')

# Check for extensions.decision_layer
if 'extensions' in data and 'decision_layer' in data['extensions']:
    dl = data['extensions']['decision_layer']
    print('✓ DECISION_LAYER FOUND!')
    print(f'  - version: {dl.get(\"version\")}')
    print(f'  - engagement_decision: {dl.get(\"engagement_decision\")}')
    if 'interpretation' in dl:
        print('  - interpretation present: YES')
else:
    print('✗ Decision layer NOT found in extensions')
    if 'extensions' in data:
        print(f'  Extensions keys: {list(data[\"extensions\"].keys())}')
    else:
        print('  No extensions field in response')
"
else
    echo "✗ Invalid JSON response"
    echo "$RESPONSE" | head -20
fi

echo ""
echo "TEST 2: Combined (text + image) analysis"
echo "------------------------"
RESPONSE=$(curl -s -X POST "$STAGING_URL/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -H "X-Client-Type: staging-test" \
  -d '{
    "content": "Check out this amazing sunset!",
    "image_url": "https://example.com/sunset.jpg",
    "platform": "linkedin"
  }')

if echo "$RESPONSE" | python3 -m json.tool > /dev/null 2>&1; then
    echo "✓ Valid JSON response received"

    echo "$RESPONSE" | python3 -c "
import json
import sys
data = json.loads(sys.stdin.read())

if 'extensions' in data and 'decision_layer' in data['extensions']:
    print('✓ DECISION_LAYER FOUND in combined mode!')
else:
    print('✗ Decision layer NOT found in combined mode')
"
else
    echo "✗ Invalid JSON response"
fi

echo ""
echo "==================================="
echo "TEST COMPLETE"
echo "==================================="