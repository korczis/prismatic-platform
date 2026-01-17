#!/bin/bash

echo "========================================="
echo "STAGING DEPLOYMENT VERIFICATION"
echo "Target: sparkline-staging.fly.dev"
echo "Time: $(date)"
echo "========================================="

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to test API endpoint
test_interpretation_field() {
    echo -e "\n${YELLOW}Testing interpretation field structure...${NC}"

    # Make API request
    response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/insights \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer test_token" \
        -d '{
            "api_key": "test_key",
            "content": "Bitcoin reached 100000 for the first time ever. This is a major milestone for cryptocurrency.",
            "author": "Verification Test"
        }' 2>/dev/null)

    # Check if we got a response
    if [ -z "$response" ]; then
        echo -e "${RED}✗ No response from API${NC}"
        return 1
    fi

    # Check response structure
    echo "Raw response (first 500 chars):"
    echo "$response" | head -c 500
    echo -e "\n"

    # Extract and check interpretation field type
    interpretation_type=$(echo "$response" | jq -r '.data.interpretation | type' 2>/dev/null)

    if [ "$interpretation_type" = "object" ]; then
        echo -e "${GREEN}✓ interpretation field is MAP (object)${NC}"

        # Check for required keys
        echo -e "\nChecking required keys:"

        has_headline=$(echo "$response" | jq '.data.interpretation.headline' 2>/dev/null)
        has_summary=$(echo "$response" | jq '.data.interpretation.summary' 2>/dev/null)
        has_what=$(echo "$response" | jq '.data.interpretation.what_is_happening' 2>/dev/null)
        has_why=$(echo "$response" | jq '.data.interpretation.why_this_limits' 2>/dev/null)

        if [ "$has_headline" != "null" ]; then
            echo -e "${GREEN}  ✓ headline present${NC}"
        else
            echo -e "${RED}  ✗ headline missing${NC}"
        fi

        if [ "$has_summary" != "null" ]; then
            echo -e "${GREEN}  ✓ summary present${NC}"
        else
            echo -e "${RED}  ✗ summary missing${NC}"
        fi

        if [ "$has_what" != "null" ]; then
            echo -e "${GREEN}  ✓ what_is_happening present${NC}"
        else
            echo -e "${RED}  ✗ what_is_happening missing${NC}"
        fi

        if [ "$has_why" != "null" ]; then
            echo -e "${GREEN}  ✓ why_this_limits present${NC}"
        else
            echo -e "${RED}  ✗ why_this_limits missing${NC}"
        fi

        # Display interpretation structure
        echo -e "\n${YELLOW}Interpretation structure:${NC}"
        echo "$response" | jq '.data.interpretation' 2>/dev/null

        return 0

    elif [ "$interpretation_type" = "string" ]; then
        echo -e "${RED}✗ interpretation field is STRING (should be MAP)${NC}"
        echo "String value:"
        echo "$response" | jq '.data.interpretation' 2>/dev/null
        return 1
    else
        echo -e "${RED}✗ Unknown interpretation type: $interpretation_type${NC}"
        return 1
    fi
}

# Test health endpoint
echo -e "\n${YELLOW}1. Testing health endpoint...${NC}"
health_response=$(curl -s https://sparkline-staging.fly.dev/webhooks/health)
health_status=$(echo "$health_response" | jq -r '.status' 2>/dev/null)

if [ "$health_status" = "healthy" ]; then
    echo -e "${GREEN}✓ Health endpoint responding: $health_status${NC}"
else
    echo -e "${RED}✗ Health endpoint issue: $health_response${NC}"
fi

# Test interpretation field
echo -e "\n${YELLOW}2. Testing interpretation field fix...${NC}"
test_interpretation_field

# Check application logs
echo -e "\n${YELLOW}3. Checking recent application logs...${NC}"
echo "Fetching last 20 log entries..."
fly logs -a sparkline-staging -n | tail -20 | grep -E "(error|Error|ERROR|exception|Exception)" || echo -e "${GREEN}✓ No errors found in recent logs${NC}"

# Check machine status
echo -e "\n${YELLOW}4. Checking machine status...${NC}"
fly status -a sparkline-staging | head -15

# Performance check
echo -e "\n${YELLOW}5. Testing response time...${NC}"
response_time=$(curl -s -o /dev/null -w "%{time_total}" https://sparkline-staging.fly.dev/webhooks/health)
echo "Health endpoint response time: ${response_time}s"

if (( $(echo "$response_time < 1" | bc -l) )); then
    echo -e "${GREEN}✓ Response time is good${NC}"
else
    echo -e "${YELLOW}⚠ Response time is slow (>1s)${NC}"
fi

echo -e "\n========================================="
echo "VERIFICATION SUMMARY"
echo "========================================="
echo -e "${GREEN}Deployment Status: COMPLETED${NC}"
echo "App: sparkline-staging"
echo "URL: https://sparkline-staging.fly.dev"
echo "Health: $health_status"
echo "Interpretation Field: $interpretation_type"
echo "========================================="