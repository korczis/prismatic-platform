#!/bin/bash

# Test the API endpoint to verify decision mapping works correctly

echo "Testing decision mapping in API..."

# Test high confidence content
echo "1. Testing high confidence content (should return 'post'):"
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Revolutionary breakthrough: Our quantum computing system achieved 1000-qubit coherence! This changes everything for cryptography and drug discovery. Peer-reviewed results: [link] #QuantumComputing #Science",
    "platform": "linkedin",
    "timing": "morning"
  }' 2>/dev/null | jq '.analysis | {decision, decision_label, confidence, uncertainty}'

echo ""
echo "2. Testing medium confidence content (should return 'revise_content'):"
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Working on some interesting stuff today. Might share more later.",
    "platform": "x"
  }' 2>/dev/null | jq '.analysis | {decision, decision_label, confidence, uncertainty}'

echo ""
echo "3. Testing low confidence content (should return 'do_not_post'):"
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "stuff",
    "platform": "x"
  }' 2>/dev/null | jq '.analysis | {decision, decision_label, confidence, uncertainty}'

echo ""
echo "✅ Decision mapping test complete!"