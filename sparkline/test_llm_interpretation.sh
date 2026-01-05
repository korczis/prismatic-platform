#!/bin/bash

# Test script for LLM interpretation feature
# Tests both interpret=false (default) and interpret=true

BASE_URL="http://localhost:4000/api/sparkline/v1/analyze"

echo "=========================================="
echo "Testing LLM Interpretation Feature"
echo "=========================================="

# Test 1: Default behavior (interpret=false)
echo ""
echo "TEST 1: Default behavior (no interpret param)"
echo "Expected: Template-based interpretation"
echo "------------------------------------------"

curl -X POST "${BASE_URL}" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Just launched our new AI platform after 18 months of development! 🚀",
    "platform": "linkedin"
  }' 2>/dev/null | jq '.interpretation'

# Test 2: Explicit interpret=false
echo ""
echo "TEST 2: Explicit interpret=false"
echo "Expected: Template-based interpretation"
echo "------------------------------------------"

curl -X POST "${BASE_URL}?interpret=false" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Breaking news in tech today!",
    "platform": "x"
  }' 2>/dev/null | jq '.interpretation'

# Test 3: LLM interpretation (interpret=true)
echo ""
echo "TEST 3: LLM interpretation (interpret=true)"
echo "Expected: LLM-generated or fallback with warning"
echo "------------------------------------------"

RESPONSE=$(curl -X POST "${BASE_URL}?interpret=true" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Excited to share our latest research findings on quantum computing applications!",
    "platform": "x"
  }' 2>/dev/null)

echo "Interpretation:"
echo "$RESPONSE" | jq '.interpretation'

echo ""
echo "Warnings (if any):"
echo "$RESPONSE" | jq '.meta.warnings'

# Test 4: Verify backward compatibility
echo ""
echo "TEST 4: Backward compatibility check"
echo "Expected: All standard fields present"
echo "------------------------------------------"

curl -X POST "${BASE_URL}" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test content for compatibility",
    "platform": "instagram"
  }' 2>/dev/null | jq 'keys' | head -20

echo ""
echo "=========================================="
echo "Tests completed!"
echo "=========================================="