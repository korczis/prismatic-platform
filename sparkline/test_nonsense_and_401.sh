#!/bin/bash

# Script to test both nonsense detection and Anthropic 401 fix
# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

API_URL="http://localhost:4002/api/sparkline/v1/analyze"

echo -e "${YELLOW}=== Testing Sparkline Nonsense Detection and Interpretation ===${NC}\n"

# Test 1: Normal text without interpretation (should work)
echo -e "${GREEN}Test 1: Normal text WITHOUT interpretation (no LLM call)${NC}"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Just launched our new AI-powered content optimization platform! After 18 months of development, we are finally ready to help creators.",
    "platform": "linkedin"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${GREEN}Test 2: Normal text WITH interpretation (tests Anthropic API)${NC}"
curl -s -X POST "$API_URL?interpret=true" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Just launched our new AI-powered content optimization platform! After 18 months of development, we are finally ready to help creators.",
    "platform": "linkedin"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${GREEN}Test 3: Repetitive nonsense (bbbbbbb)${NC}"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "bbbbbbbbb",
    "platform": "linkedin"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${GREEN}Test 4: Keyboard mashing${NC}"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "asdfqwerasdfqwer",
    "platform": "x"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${GREEN}Test 5: Too short input${NC}"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "hi",
    "platform": "x"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${GREEN}Test 6: Low diversity (ababab)${NC}"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "ababababababab",
    "platform": "instagram"
  }' | jq '.interpretation, .analysis.decision, .meta.warnings'

echo -e "\n${YELLOW}=== Testing Complete ===${NC}"
echo -e "Check for:"
echo -e "  1. Normal text without interpret=true uses template (fast)"
echo -e "  2. Normal text with interpret=true either works (if API key set) or shows 401 warning"
echo -e "  3. Nonsense inputs all return decision='needs_revision' with appropriate warnings"