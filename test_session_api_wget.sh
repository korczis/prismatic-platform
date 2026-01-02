#!/bin/bash
#
# Session API Test Scripts (wget version)
# Tests the guest user session management API endpoints using wget
#
# Usage: ./test_session_api_wget.sh [base_url]
# Default base_url: http://localhost:4000
#

BASE_URL=${1:-"http://localhost:4000"}
API_BASE="$BASE_URL/api"

echo "🧪 Testing Session API with wget at $API_BASE"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Create temp directory for wget outputs
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# Function to test an endpoint with wget
test_endpoint_wget() {
    local method=$1
    local endpoint=$2
    local description=$3
    local expected_status=${4:-200}

    echo -e "${BLUE}$description${NC}"
    echo "  $method $endpoint"

    local response_file="$TEMP_DIR/response.json"
    local headers_file="$TEMP_DIR/headers.txt"

    # Make the request with wget
    if [ "$method" = "GET" ]; then
        wget --quiet --output-document="$response_file" \
             --save-headers --output-file="$headers_file" \
             --header="Content-Type: application/json" \
             --header="Accept: application/json" \
             "$API_BASE$endpoint" 2>/dev/null
    elif [ "$method" = "POST" ]; then
        wget --quiet --output-document="$response_file" \
             --save-headers --output-file="$headers_file" \
             --method=POST \
             --header="Content-Type: application/json" \
             --header="Accept: application/json" \
             --body-data='' \
             "$API_BASE$endpoint" 2>/dev/null
    elif [ "$method" = "DELETE" ]; then
        wget --quiet --output-document="$response_file" \
             --save-headers --output-file="$headers_file" \
             --method=DELETE \
             --header="Content-Type: application/json" \
             --header="Accept: application/json" \
             "$API_BASE$endpoint" 2>/dev/null
    fi

    # Extract status code from headers if file exists
    if [ -f "$headers_file" ] && [ -s "$headers_file" ]; then
        status_code=$(head -n1 "$headers_file" | grep -o '[0-9][0-9][0-9]' | head -n1)
    else
        status_code="000"
    fi

    # Check status code
    if [ "$status_code" = "$expected_status" ]; then
        echo -e "  ${GREEN}✅ Status: $status_code${NC}"
    else
        echo -e "  ${RED}❌ Status: $status_code (expected $expected_status)${NC}"
    fi

    # Show response if file exists and has content
    if [ -f "$response_file" ] && [ -s "$response_file" ]; then
        echo "  Response:"
        if command -v jq &> /dev/null && jq . "$response_file" >/dev/null 2>&1; then
            jq . "$response_file" | sed 's/^/    /'
        else
            cat "$response_file" | sed 's/^/    /'
        fi
    else
        echo "  Response: (empty or error)"
    fi

    echo
}

# Function to check if server is running
check_server_wget() {
    local health_file="$TEMP_DIR/health.json"

    if wget --quiet --timeout=5 --tries=1 \
           --output-document="$health_file" \
           "$BASE_URL/api/health" 2>/dev/null; then
        echo -e "${GREEN}✅ Server is running at $BASE_URL${NC}"
        return 0
    else
        echo -e "${RED}❌ Server not reachable at $BASE_URL${NC}"
        echo "   Please start the Phoenix server with: mix phx.server"
        echo "   Or check if the server is running on a different port"
        return 1
    fi
}

# Function to test SwaggerUI with wget
test_swaggerui_wget() {
    echo -e "${BLUE}Testing SwaggerUI Integration${NC}"

    local spec_file="$TEMP_DIR/openapi.json"
    local ui_file="$TEMP_DIR/swaggerui.html"

    # Test OpenAPI spec endpoint
    echo "  GET /api/openapi (OpenAPI specification)"
    if wget --quiet --output-document="$spec_file" \
           "$BASE_URL/api/openapi" 2>/dev/null && [ -s "$spec_file" ]; then
        echo -e "  ${GREEN}✅ OpenAPI spec available${NC}"
    else
        echo -e "  ${RED}❌ OpenAPI spec failed${NC}"
    fi

    # Test SwaggerUI page
    echo "  GET /swaggerui (Swagger UI page)"
    if wget --quiet --output-document="$ui_file" \
           "$BASE_URL/swaggerui/" 2>/dev/null && [ -s "$ui_file" ]; then
        echo -e "  ${GREEN}✅ SwaggerUI page available${NC}"
        echo "  📖 Visit $BASE_URL/swaggerui to test API interactively"
    else
        echo -e "  ${RED}❌ SwaggerUI failed${NC}"
    fi

    echo
}

# Main test execution
main() {
    # Check if server is running
    if ! check_server_wget; then
        echo
        echo "Example commands to run when server is up:"
        echo "  ./test_session_api_wget.sh"
        echo "  ./test_session_api_wget.sh http://localhost:4000"
        echo "  ./test_session_api_wget.sh https://your-domain.com"
        exit 1
    fi

    echo

    # Test session endpoints
    test_endpoint_wget "GET" "/session" "Get current session information"
    test_endpoint_wget "POST" "/session/guest" "Create guest session"
    test_endpoint_wget "GET" "/session" "Get session after guest creation"
    test_endpoint_wget "DELETE" "/session" "Destroy current session"
    test_endpoint_wget "GET" "/session" "Get session after destruction"

    # Test SwaggerUI integration
    test_swaggerui_wget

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
    echo "Example wget commands:"
    echo "  wget -O- $API_BASE/session"
    echo "  wget -O- --method=POST $API_BASE/session/guest"
    echo "  wget -O- --method=DELETE $API_BASE/session"
}

# Check if wget is available
if ! command -v wget &> /dev/null; then
    echo "Error: wget not found. Please install wget or use the curl version:"
    echo "  brew install wget (macOS) or apt-get install wget (Ubuntu)"
    echo "  Or run: ./test_session_api.sh (curl version)"
    exit 1
fi

# Run main function
main "$@"