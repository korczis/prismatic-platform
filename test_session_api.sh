#!/bin/bash
#
# Session API Test Scripts
# Tests the guest user session management API endpoints
#
# Usage: ./test_session_api.sh [base_url]
# Default base_url: http://localhost:4000
#

BASE_URL=${1:-"http://localhost:4000"}
API_BASE="$BASE_URL/api"

echo "🧪 Testing Session API at $API_BASE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Function to test an endpoint
test_endpoint() {
    local method=$1
    local endpoint=$2
    local description=$3
    local expected_status=${4:-200}

    echo -e "${BLUE}$description${NC}"
    echo "  $method $endpoint"

    # Make the request and capture both response and status
    if [ "$method" = "GET" ]; then
        response=$(curl -s -w "\n%{http_code}" "$API_BASE$endpoint" \
                       -H "Content-Type: application/json" \
                       -H "Accept: application/json")
    elif [ "$method" = "POST" ]; then
        response=$(curl -s -w "\n%{http_code}" -X POST "$API_BASE$endpoint" \
                       -H "Content-Type: application/json" \
                       -H "Accept: application/json")
    elif [ "$method" = "DELETE" ]; then
        response=$(curl -s -w "\n%{http_code}" -X DELETE "$API_BASE$endpoint" \
                       -H "Content-Type: application/json" \
                       -H "Accept: application/json")
    fi

    # Parse response and status
    status_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n-1)

    # Check status code
    if [ "$status_code" = "$expected_status" ]; then
        echo -e "  ${GREEN}✅ Status: $status_code${NC}"
    else
        echo -e "  ${RED}❌ Status: $status_code (expected $expected_status)${NC}"
    fi

    # Pretty print JSON if valid
    if echo "$body" | jq . >/dev/null 2>&1; then
        echo "  Response:"
        echo "$body" | jq . | sed 's/^/    /'
    else
        echo "  Response: $body"
    fi

    echo
}

# Function to check if server is running
check_server() {
    if curl -s --max-time 5 "$BASE_URL/api/health" >/dev/null 2>&1; then
        echo -e "${GREEN}✅ Server is running at $BASE_URL${NC}"
        return 0
    else
        echo -e "${RED}❌ Server not reachable at $BASE_URL${NC}"
        echo "   Please start the Phoenix server with: mix phx.server"
        echo "   Or check if the server is running on a different port"
        return 1
    fi
}

# Function to test SwaggerUI
test_swaggerui() {
    echo -e "${BLUE}Testing SwaggerUI Integration${NC}"

    # Test OpenAPI spec endpoint
    echo "  GET /api/openapi (OpenAPI specification)"
    spec_response=$(curl -s -w "%{http_code}" "$BASE_URL/api/openapi")
    spec_status=$(echo "$spec_response" | tail -c 3)

    if [ "$spec_status" = "200" ]; then
        echo -e "  ${GREEN}✅ OpenAPI spec available${NC}"
    else
        echo -e "  ${RED}❌ OpenAPI spec failed: $spec_status${NC}"
    fi

    # Test SwaggerUI page
    echo "  GET /swaggerui (Swagger UI page)"
    ui_response=$(curl -s -w "%{http_code}" "$BASE_URL/swaggerui/")
    ui_status=$(echo "$ui_response" | tail -c 3)

    if [ "$ui_status" = "200" ]; then
        echo -e "  ${GREEN}✅ SwaggerUI page available${NC}"
        echo "  📖 Visit $BASE_URL/swaggerui to test API interactively"
    else
        echo -e "  ${RED}❌ SwaggerUI failed: $ui_status${NC}"
    fi

    echo
}

# Main test execution
main() {
    # Check if server is running
    if ! check_server; then
        echo
        echo "Example commands to run when server is up:"
        echo "  ./test_session_api.sh"
        echo "  ./test_session_api.sh http://localhost:4000"
        echo "  ./test_session_api.sh https://your-domain.com"
        exit 1
    fi

    echo

    # Test session endpoints
    test_endpoint "GET" "/session" "Get current session information"
    test_endpoint "POST" "/session/guest" "Create guest session"
    test_endpoint "GET" "/session" "Get session after guest creation"
    test_endpoint "DELETE" "/session" "Destroy current session"
    test_endpoint "GET" "/session" "Get session after destruction"

    # Test SwaggerUI integration
    test_swaggerui

    # Summary
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "${GREEN}✅ Session API testing complete!${NC}"
    echo
    echo "API Endpoints tested:"
    echo "  • GET $API_BASE/session - Current session info"
    echo "  • POST $API_BASE/session/guest - Create guest session"
    echo "  • DELETE $API_BASE/session - Destroy session"
    echo
    echo "Documentation:"
    echo "  • OpenAPI Spec: $BASE_URL/api/openapi"
    echo "  • SwaggerUI: $BASE_URL/swaggerui"
    echo
    echo "Usage examples:"
    echo "  curl $API_BASE/session"
    echo "  curl -X POST $API_BASE/session/guest"
    echo "  curl -X DELETE $API_BASE/session"
}

# Check if jq is available for JSON formatting
if ! command -v jq &> /dev/null; then
    echo "Warning: jq not found. JSON responses will not be formatted."
    echo "Install jq for better output: brew install jq (macOS) or apt-get install jq (Ubuntu)"
fi

# Run main function
main "$@"