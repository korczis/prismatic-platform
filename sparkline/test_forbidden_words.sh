#!/bin/bash

# Manual test script for forbidden words elimination

echo "=== Testing Forbidden Words Elimination System ==="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test 1: Check that forbidden words are in the list
echo "1. Checking forbidden words detection..."
iex -S mix <<EOF | grep -q "true"
alias Sparkline.Analysis.OutputRewriteLLM
OutputRewriteLLM.contains_forbidden_words?("You should optimize this")
EOF

if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ Forbidden word detection working${NC}"
else
  echo -e "${RED}✗ Forbidden word detection failed${NC}"
fi

# Test 2: Check safe text passes through
echo ""
echo "2. Checking clean text passes through..."
iex -S mix <<EOF | grep -q "false"
alias Sparkline.Analysis.OutputRewriteLLM
OutputRewriteLLM.contains_forbidden_words?("Analysis complete")
EOF

if [ $? -eq 0 ]; then
  echo -e "${GREEN}✓ Clean text correctly identified${NC}"
else
  echo -e "${RED}✗ Clean text detection failed${NC}"
fi

# Test 3: Test fallback generation
echo ""
echo "3. Testing fallback generation (no API key)..."
export ANTHROPIC_API_KEY=""
iex -S mix <<EOF
alias Sparkline.Analysis.OutputRewriteLLM
{:ok, result} = OutputRewriteLLM.rewrite(%{
  text: "You should optimize this",
  context: "interpretation",
  field_name: "headline"
})
IO.puts("Result: #{result}")
EOF

# Test 4: Test InterpretationLayer integration
echo ""
echo "4. Testing InterpretationLayer integration..."
iex -S mix <<EOF
alias Sparkline.Analysis.InterpretationLayer
result = InterpretationLayer.interpret(%{
  decision: :review,
  confidence: 0.75,
  platform: :linkedin,
  failure_reasons: []
})
case result do
  {:error, _, msg} -> IO.puts("ERROR: #{msg}")
  map -> IO.puts("SUCCESS: Got clean interpretation")
end
EOF

echo ""
echo "=== Manual Verification Steps ==="
echo ""
echo "To manually test the full API flow:"
echo ""
echo "1. Start the server:"
echo "   mix phx.server"
echo ""
echo "2. Make a test request:"
echo '   curl -X POST http://localhost:4000/api/sparkline/v1/analyze \'
echo '     -H "Content-Type: application/json" \'
echo '     -H "Authorization: Bearer YOUR_API_KEY" \'
echo '     -d "{"content":"Test content","platform":"linkedin"}" | jq'
echo ""
echo "3. Check the response for forbidden words in:"
echo "   - interpretation.headline"
echo "   - interpretation.what_is_happening"
echo "   - interpretation.why_this_limits"
echo "   - interpretation.summary"
echo "   - counterfactuals[].explanation"
echo ""
echo "4. Verify no HTTP 500 errors occur"
echo ""