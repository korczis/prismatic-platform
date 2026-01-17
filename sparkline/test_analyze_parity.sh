#!/bin/bash

# Test regular analyze endpoint parity between PROD and STAGING

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Testing analyze endpoint parity between PROD and STAGING${NC}"
echo "=================================================="

# Test data
CONTENT="Breaking news: Revolutionary AI system achieves consciousness milestone in testing labs today."

# Create test payload
PAYLOAD=$(cat <<EOF
{
  "content": "$CONTENT",
  "author_followers": 5000,
  "is_author_verified": true
}
EOF
)

# Function to test endpoint
test_endpoint() {
    local ENV_NAME=$1
    local URL=$2
    local OUTPUT_FILE=$3

    echo -e "\n${GREEN}Testing $ENV_NAME environment:${NC}"
    echo "URL: $URL"
    echo "Output: $OUTPUT_FILE"

    # Make request
    curl -X POST "$URL" \
        -H "Content-Type: application/json" \
        -H "Accept: application/json" \
        -d "$PAYLOAD" \
        -w "\nHTTP Status: %{http_code}\n" \
        -o "$OUTPUT_FILE" \
        2>/dev/null

    # Pretty print response
    if [ -f "$OUTPUT_FILE" ]; then
        echo -e "${GREEN}Response saved to $OUTPUT_FILE${NC}"
        # Show only structure, not full response (too large)
        echo "Response keys:"
        jq -r 'keys[]' "$OUTPUT_FILE" 2>/dev/null || echo "Error parsing JSON"
    fi
}

# Test PROD
test_endpoint "PROD" \
    "https://sparkline.fly.dev/api/v1/analyze" \
    "prod_analyze_response.json"

# Test STAGING
test_endpoint "STAGING" \
    "https://sparkline-staging.fly.dev/api/v1/analyze" \
    "staging_analyze_response.json"

echo -e "\n${YELLOW}Comparing response structures:${NC}"
echo "=================================================="

# Compare JSON top-level keys
if [ -f "prod_analyze_response.json" ] && [ -f "staging_analyze_response.json" ]; then
    echo -e "${GREEN}PROD top-level keys:${NC}"
    jq -r 'keys[]' prod_analyze_response.json 2>/dev/null | sort > prod_analyze_keys.txt
    cat prod_analyze_keys.txt

    echo -e "\n${GREEN}STAGING top-level keys:${NC}"
    jq -r 'keys[]' staging_analyze_response.json 2>/dev/null | sort > staging_analyze_keys.txt
    cat staging_analyze_keys.txt

    echo -e "\n${YELLOW}Difference analysis:${NC}"
    if diff -q prod_analyze_keys.txt staging_analyze_keys.txt > /dev/null; then
        echo -e "${GREEN}✓ Response structures are IDENTICAL!${NC}"
    else
        echo -e "${RED}✗ Response structures differ:${NC}"
        diff -u prod_analyze_keys.txt staging_analyze_keys.txt || true
    fi

    # Check canonical output
    echo -e "\n${YELLOW}Checking for canonical output:${NC}"
    echo -e "${GREEN}PROD has 'canonical':${NC}"
    jq 'has("canonical")' prod_analyze_response.json
    echo -e "${GREEN}STAGING has 'canonical':${NC}"
    jq 'has("canonical")' staging_analyze_response.json

    # Check canonical structure if present
    if jq -e '.canonical' prod_analyze_response.json > /dev/null 2>&1; then
        echo -e "\n${GREEN}PROD canonical keys:${NC}"
        jq -r '.canonical | keys[]' prod_analyze_response.json 2>/dev/null | sort
    fi

    if jq -e '.canonical' staging_analyze_response.json > /dev/null 2>&1; then
        echo -e "\n${GREEN}STAGING canonical keys:${NC}"
        jq -r '.canonical | keys[]' staging_analyze_response.json 2>/dev/null | sort
    fi
fi

echo -e "\n${GREEN}Parity test complete!${NC}"