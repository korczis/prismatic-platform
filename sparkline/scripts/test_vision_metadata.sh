#!/bin/bash

# Test vision metadata fix on staging
# Usage: ./scripts/test_vision_metadata.sh

set -e

BASE_URL="https://api.viral.expert"
CREDS_FILE="/Users/linhnguyen/dev/prismatic-platform/sparkline/staging_login.rtf"
SMOKE_RUNS_DIR="$(dirname "$0")/_smoke_runs"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Testing Vision Metadata Fix${NC}"
echo "================================"

# Extract credentials
if [ ! -f "$CREDS_FILE" ]; then
    echo -e "${RED}Error: Credentials file not found at $CREDS_FILE${NC}" >&2
    exit 1
fi

EMAIL=$(grep '"email":' "$CREDS_FILE" 2>/dev/null | sed 's/.*"email": *"\([^"]*\)".*/\1/' || true)
PASSWORD=$(grep '"password":' "$CREDS_FILE" 2>/dev/null | sed 's/.*"password": *"\([^"]*\)".*/\1/' || true)

if [ -z "$EMAIL" ] || [ -z "$PASSWORD" ]; then
    echo -e "${RED}Error: Could not extract credentials${NC}" >&2
    exit 1
fi

# Login to get JWT
echo "1. Logging in..."
LOGIN_RESPONSE=$(curl -s -X POST "$BASE_URL/api/auth/email/login" \
  -H "Content-Type: application/json" \
  -H "X-Client-Source: smoke-test" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")

JWT=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token')
if [ -z "$JWT" ] || [ "$JWT" = "null" ]; then
    echo -e "${RED}Error: Login failed${NC}" >&2
    echo "Response: $LOGIN_RESPONSE"
    exit 1
fi

# Get workspace ID
echo "2. Getting workspace..."
WORKSPACES=$(curl -s -X GET "$BASE_URL/api/v1/workspaces" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Client-Source: smoke-test")

WORKSPACE_ID=$(echo "$WORKSPACES" | jq -r '.data[0].id')
if [ -z "$WORKSPACE_ID" ] || [ "$WORKSPACE_ID" = "null" ]; then
    echo -e "${RED}Error: No workspace found${NC}" >&2
    exit 1
fi

echo "   Workspace ID: $WORKSPACE_ID"

# Test with vision
echo -e "\n${YELLOW}3. Testing with vision (combined input)${NC}"
VISION_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/analyze_jwt?wait=true&timeout_ms=10000" \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "X-Client-Source: smoke-test" \
  -d '{
    "content": "Check out this amazing sunset photo! The colors are incredible",
    "image_url": "https://images.unsplash.com/photo-1506905925346-21bda4d32df4?w=800",
    "platform": "instagram",
    "interpret": false
  }')

# Extract key metadata fields
INPUT_TYPE=$(echo "$VISION_RESPONSE" | jq -r '.meta.input_type')
VISION_ANALYZED=$(echo "$VISION_RESPONSE" | jq -r '.meta.vision_analyzed')
VISION_STATUS=$(echo "$VISION_RESPONSE" | jq -r '.meta.vision.status')
VISION_PROVIDER=$(echo "$VISION_RESPONSE" | jq -r '.meta.vision.provider')
VISION_CONFIDENCE=$(echo "$VISION_RESPONSE" | jq -r '.meta.vision.confidence')
VISION_DURATION=$(echo "$VISION_RESPONSE" | jq -r '.meta.vision.duration_ms')

echo "   Results:"
echo "   - input_type: $INPUT_TYPE"
echo "   - vision_analyzed: $VISION_ANALYZED"
echo "   - vision.status: $VISION_STATUS"
echo "   - vision.provider: $VISION_PROVIDER"
echo "   - vision.confidence: $VISION_CONFIDENCE"
echo "   - vision.duration_ms: $VISION_DURATION"

# Check results
ERRORS=0
if [ "$INPUT_TYPE" = "text" ] || [ "$INPUT_TYPE" = "0" ]; then
    echo -e "   ${RED}✗ FAIL: input_type shows '$INPUT_TYPE' instead of 'combined' or '2'${NC}"
    ERRORS=$((ERRORS + 1))
else
    echo -e "   ${GREEN}✓ PASS: input_type correctly shows '$INPUT_TYPE'${NC}"
fi

if [ "$VISION_ANALYZED" = "false" ]; then
    echo -e "   ${RED}✗ FAIL: vision_analyzed shows 'false' instead of 'true'${NC}"
    ERRORS=$((ERRORS + 1))
else
    echo -e "   ${GREEN}✓ PASS: vision_analyzed correctly shows 'true'${NC}"
fi

if [ "$VISION_STATUS" = "skipped" ] || [ "$VISION_STATUS" = "null" ]; then
    echo -e "   ${RED}✗ FAIL: vision.status shows '$VISION_STATUS' instead of 'success'${NC}"
    ERRORS=$((ERRORS + 1))
else
    echo -e "   ${GREEN}✓ PASS: vision.status correctly shows '$VISION_STATUS'${NC}"
fi

# Test text-only for comparison
echo -e "\n${YELLOW}4. Testing text-only (baseline)${NC}"
TEXT_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/analyze_jwt?wait=true&timeout_ms=5000" \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json" \
  -H "X-Workspace-ID: $WORKSPACE_ID" \
  -H "X-Client-Source: smoke-test" \
  -d '{
    "content": "Just text content with no image",
    "platform": "x",
    "interpret": false
  }')

TEXT_INPUT_TYPE=$(echo "$TEXT_RESPONSE" | jq -r '.meta.input_type')
TEXT_VISION_ANALYZED=$(echo "$TEXT_RESPONSE" | jq -r '.meta.vision_analyzed')
TEXT_VISION_STATUS=$(echo "$TEXT_RESPONSE" | jq -r '.meta.vision.status')

echo "   Results:"
echo "   - input_type: $TEXT_INPUT_TYPE"
echo "   - vision_analyzed: $TEXT_VISION_ANALYZED"
echo "   - vision.status: $TEXT_VISION_STATUS"

if [ "$TEXT_VISION_STATUS" = "skipped" ] && [ "$TEXT_VISION_ANALYZED" = "false" ]; then
    echo -e "   ${GREEN}✓ PASS: Text-only correctly shows skipped vision${NC}"
else
    echo -e "   ${RED}✗ FAIL: Text-only vision metadata incorrect${NC}"
    ERRORS=$((ERRORS + 1))
fi

# Summary
echo -e "\n${YELLOW}================================${NC}"
if [ $ERRORS -eq 0 ]; then
    echo -e "${GREEN}✓ ALL TESTS PASSED!${NC}"
    echo "Vision metadata is being correctly reported."
else
    echo -e "${RED}✗ $ERRORS TESTS FAILED${NC}"
    echo "Vision metadata still has issues."

    # Save full responses for debugging
    mkdir -p "$SMOKE_RUNS_DIR"
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    echo "$VISION_RESPONSE" | jq '.' > "$SMOKE_RUNS_DIR/vision_response_$TIMESTAMP.json"
    echo "$TEXT_RESPONSE" | jq '.' > "$SMOKE_RUNS_DIR/text_response_$TIMESTAMP.json"
    echo "Full responses saved to $SMOKE_RUNS_DIR/"
fi

exit $ERRORS