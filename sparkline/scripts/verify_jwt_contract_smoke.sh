#!/bin/bash
set -euo pipefail

# JWT Contract Smoke Test Script
# Verifies that JWT endpoints return valid Golden CORE + extensions responses
#
# Required Environment Variables:
# - API_BASE_URL: Base URL for API (e.g., https://sparkline.fly.dev)
# - JWT_TOKEN: Valid JWT token for authentication
#
# Optional:
# - DEBUG=1: Enable debug output

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
TIMEOUT=30
DEBUG=${DEBUG:-0}

# Check required environment variables
check_env() {
    if [[ -z "${API_BASE_URL:-}" ]]; then
        echo -e "${RED}ERROR: API_BASE_URL environment variable is required${NC}" >&2
        echo "Example: export API_BASE_URL=https://sparkline.fly.dev" >&2
        exit 1
    fi

    if [[ -z "${JWT_TOKEN:-}" ]]; then
        echo -e "${RED}ERROR: JWT_TOKEN environment variable is required${NC}" >&2
        echo "Example: export JWT_TOKEN=your_jwt_token_here" >&2
        exit 1
    fi

    # Remove trailing slash from API_BASE_URL
    API_BASE_URL=${API_BASE_URL%/}
}

# Debug logging
debug() {
    if [[ $DEBUG -eq 1 ]]; then
        echo -e "${BLUE}DEBUG: $*${NC}" >&2
    fi
}

# Test JWT endpoint contract compliance
test_jwt_contract() {
    local endpoint="$API_BASE_URL/api/v1/analyze_jwt?wait=true"
    local temp_response=$(mktemp)
    local temp_headers=$(mktemp)

    echo -e "${BLUE}Testing JWT contract at: $endpoint${NC}"

    # Make the request
    debug "Making request with timeout $TIMEOUT seconds"
    local http_status
    http_status=$(curl -w "%{http_code}" -s \
        --max-time $TIMEOUT \
        -H "Authorization: Bearer $JWT_TOKEN" \
        -H "Content-Type: application/json" \
        -H "Accept: application/json" \
        -X POST \
        -d '{"text": "Test contract compliance"}' \
        -D "$temp_headers" \
        -o "$temp_response" \
        "$endpoint") || {
        echo -e "${RED}FAIL: curl request failed or timed out${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    }

    debug "HTTP Status: $http_status"
    debug "Response headers:"
    if [[ $DEBUG -eq 1 ]]; then
        cat "$temp_headers" >&2
    fi

    # Check HTTP status
    if [[ "$http_status" != "200" ]]; then
        echo -e "${RED}FAIL: Expected HTTP 200, got $http_status${NC}" >&2
        if [[ -f "$temp_response" ]]; then
            echo "Response body:" >&2
            cat "$temp_response" >&2
        fi
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi

    # Extract and validate X-Release-SHA header
    local release_sha
    release_sha=$(grep -i "x-release-sha:" "$temp_headers" | cut -d' ' -f2 | tr -d '\r\n' || echo "")
    if [[ -n "$release_sha" ]]; then
        echo -e "${GREEN}✓ X-Release-SHA header found: $release_sha${NC}"
    else
        echo -e "${YELLOW}WARNING: X-Release-SHA header not found${NC}"
    fi

    # Validate JSON response structure
    debug "Validating JSON response structure"

    # Check if response is valid JSON
    if ! jq . "$temp_response" > /dev/null 2>&1; then
        echo -e "${RED}FAIL: Response is not valid JSON${NC}" >&2
        echo "Response body:" >&2
        cat "$temp_response" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi

    # Count top-level keys
    local key_count
    key_count=$(jq 'keys | length' "$temp_response")
    debug "Top-level key count: $key_count"

    if [[ "$key_count" != "10" ]]; then
        echo -e "${RED}FAIL: Expected exactly 10 top-level keys, got $key_count${NC}" >&2
        echo "Keys found:" >&2
        jq 'keys' "$temp_response" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi
    echo -e "${GREEN}✓ Exactly 10 top-level keys found${NC}"

    # Check required Golden CORE keys
    local required_keys=('meta' 'analysis' 'analysis_traits' 'platform_intelligence' 'interpretation' 'counterfactuals' 'counterfactuals_all' 'explanations' 'debug_available' 'extensions')

    for key in "${required_keys[@]}"; do
        if ! jq -e "has(\"$key\")" "$temp_response" > /dev/null; then
            echo -e "${RED}FAIL: Missing required key: $key${NC}" >&2
            cleanup_temp_files "$temp_response" "$temp_headers"
            return 1
        fi
    done
    echo -e "${GREEN}✓ All required Golden CORE + extensions keys present${NC}"

    # Check for forbidden top-level processing_time_ms
    if jq -e 'has("processing_time_ms")' "$temp_response" > /dev/null; then
        echo -e "${RED}FAIL: Top-level processing_time_ms found (should be in meta)${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi
    echo -e "${GREEN}✓ No top-level processing_time_ms (correct)${NC}"

    # Check meta.processing_time_ms is not null
    local meta_processing_time
    meta_processing_time=$(jq -r '.meta.processing_time_ms // "null"' "$temp_response")
    if [[ "$meta_processing_time" == "null" ]]; then
        echo -e "${RED}FAIL: meta.processing_time_ms is null${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi
    echo -e "${GREEN}✓ meta.processing_time_ms is not null: $meta_processing_time${NC}"

    # Check input_type is Golden-safe (if present)
    local input_type
    input_type=$(jq -r '.meta.input_type // "missing"' "$temp_response")
    if [[ "$input_type" != "missing" && "$input_type" != "text" ]]; then
        echo -e "${RED}FAIL: meta.input_type is not Golden-safe: $input_type (should be 'text')${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi
    if [[ "$input_type" == "text" ]]; then
        echo -e "${GREEN}✓ meta.input_type is Golden-safe: $input_type${NC}"
    else
        echo -e "${YELLOW}✓ meta.input_type is missing (acceptable)${NC}"
    fi

    # Check extensions field exists (even if empty)
    if ! jq -e 'has("extensions")' "$temp_response" > /dev/null; then
        echo -e "${RED}FAIL: extensions field is missing${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi

    local extensions_type
    extensions_type=$(jq -r '.extensions | type' "$temp_response")
    if [[ "$extensions_type" != "object" ]]; then
        echo -e "${RED}FAIL: extensions field is not an object, got: $extensions_type${NC}" >&2
        cleanup_temp_files "$temp_response" "$temp_headers"
        return 1
    fi
    echo -e "${GREEN}✓ extensions field exists and is an object${NC}"

    # Success summary
    echo -e "${GREEN}✅ JWT Contract compliance verified successfully!${NC}"
    echo -e "${GREEN}   - HTTP 200 response${NC}"
    echo -e "${GREEN}   - X-Release-SHA header: ${release_sha:-'(missing)'}${NC}"
    echo -e "${GREEN}   - Exactly 10 top-level keys${NC}"
    echo -e "${GREEN}   - All Golden CORE + extensions keys present${NC}"
    echo -e "${GREEN}   - No forbidden top-level keys${NC}"
    echo -e "${GREEN}   - Contract validation passed${NC}"

    cleanup_temp_files "$temp_response" "$temp_headers"
    return 0
}

cleanup_temp_files() {
    local files=("$@")
    for file in "${files[@]}"; do
        if [[ -f "$file" ]]; then
            rm -f "$file"
        fi
    done
}

main() {
    echo -e "${BLUE}JWT Contract Smoke Test${NC}"
    echo -e "${BLUE}======================${NC}"

    check_env

    echo "Configuration:"
    echo "  API Base URL: $API_BASE_URL"
    echo "  JWT Token: ${JWT_TOKEN:0:20}..."
    echo "  Timeout: ${TIMEOUT}s"
    echo "  Debug: $([[ $DEBUG -eq 1 ]] && echo "enabled" || echo "disabled")"
    echo ""

    if test_jwt_contract; then
        echo -e "\n${GREEN}🎉 All tests passed! JWT contract is compliant.${NC}"
        exit 0
    else
        echo -e "\n${RED}❌ Tests failed! JWT contract violations detected.${NC}"
        exit 1
    fi
}

# Handle script interruption
trap 'echo -e "\n${YELLOW}Script interrupted${NC}"; exit 130' INT TERM

# Run main function
main "$@"