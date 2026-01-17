#!/bin/bash

# Test JWT parity between PROD and STAGING after deployment alignment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Testing JWT endpoint parity between PROD and STAGING${NC}"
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

    # Make request (without auth for now to see if endpoint exists)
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
        jq '.' "$OUTPUT_FILE" 2>/dev/null || cat "$OUTPUT_FILE"
    fi
}

# Test PROD
test_endpoint "PROD" \
    "https://sparkline.fly.dev/api/v1/analyze_jwt" \
    "prod_jwt_response.json"

# Test STAGING
test_endpoint "STAGING" \
    "https://sparkline-staging.fly.dev/api/v1/analyze_jwt" \
    "staging_jwt_response.json"

echo -e "\n${YELLOW}Comparing response structures:${NC}"
echo "=================================================="

# Compare JSON shapes (keys only, not values)
if [ -f "prod_jwt_response.json" ] && [ -f "staging_jwt_response.json" ]; then
    echo -e "${GREEN}PROD keys:${NC}"
    jq -r 'paths(scalars) as $p | $p | join(".")' prod_jwt_response.json | sort | uniq > prod_keys.txt
    cat prod_keys.txt

    echo -e "\n${GREEN}STAGING keys:${NC}"
    jq -r 'paths(scalars) as $p | $p | join(".")' staging_jwt_response.json | sort | uniq > staging_keys.txt
    cat staging_keys.txt

    echo -e "\n${YELLOW}Difference analysis:${NC}"
    diff -u prod_keys.txt staging_keys.txt || true
fi

echo -e "\n${GREEN}Parity test complete!${NC}"