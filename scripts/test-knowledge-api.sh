#!/usr/bin/env bash
set -euo pipefail

# Test script for DuckDB Knowledge API
# Validates all endpoints with sample queries

set -Eeuo pipefail

BASE_URL="http://localhost:4000/api/knowledge"
BOLD='\033[1m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${BOLD}DuckDB Knowledge API Test Suite${NC}\n"

# Helper function to make requests and validate
test_endpoint() {
    local name="$1"
    local url="$2"
    local expected_status="${3:-200}"

    echo -e "${BLUE}Testing:${NC} $name"
    echo -e "${BLUE}URL:${NC} $url"

    # Make request and capture status code
    response=$(curl -s -w "\n%{http_code}" "$url")
    status_code=$(echo "$response" | tail -n 1)
    body=$(echo "$response" | sed '$d')

    if [ "$status_code" -eq "$expected_status" ]; then
        echo -e "${GREEN}✓ Status: $status_code${NC}"

        # Extract query time if present
        query_time=$(echo "$body" | jq -r '.performance.query_time_ms // empty' 2>/dev/null)
        if [ -n "$query_time" ]; then
            echo -e "${GREEN}✓ Query time: ${query_time}ms${NC}"
        fi

        # Extract count if present
        count=$(echo "$body" | jq -r '.meta.total // .meta.count // empty' 2>/dev/null)
        if [ -n "$count" ]; then
            echo -e "${GREEN}✓ Results: $count${NC}"
        fi
    else
        echo -e "${RED}✗ Expected status $expected_status, got $status_code${NC}"
        echo -e "${RED}Response:${NC}"
        echo "$body" | jq . 2>/dev/null || echo "$body"
        return 1
    fi

    echo ""
}

# Test analytics first to verify database is populated
echo -e "${BOLD}1. Analytics Endpoint${NC}\n"
test_endpoint "Knowledge base analytics" "$BASE_URL/analytics"

# Test agent endpoints
echo -e "${BOLD}2. Agent Endpoints${NC}\n"
test_endpoint "Search all agents (default pagination)" "$BASE_URL/agents/search"
test_endpoint "Search agents by query" "$BASE_URL/agents/search?q=storage"
test_endpoint "Filter agents by domain" "$BASE_URL/agents/search?domain=osint"
test_endpoint "Filter agents by hierarchy level" "$BASE_URL/agents/search?hierarchy_level=2"
test_endpoint "Agent search with custom pagination" "$BASE_URL/agents/search?page=1&per_page=20"

# Get a specific agent (use first result from search)
echo -e "${BLUE}Getting first agent name...${NC}"
FIRST_AGENT=$(curl -s "$BASE_URL/agents/search?per_page=1" | jq -r '.data[0].name // empty')
if [ -n "$FIRST_AGENT" ]; then
    test_endpoint "Get agent by name: $FIRST_AGENT" "$BASE_URL/agents/$FIRST_AGENT"
else
    echo -e "${RED}✗ Could not find any agents${NC}\n"
fi

# Test 404 error
test_endpoint "Agent not found (404)" "$BASE_URL/agents/non-existent-agent-xyz" 404

# Test command endpoints
echo -e "${BOLD}3. Command Endpoints${NC}\n"
test_endpoint "Search all commands" "$BASE_URL/commands/search"
test_endpoint "Search commands by query" "$BASE_URL/commands/search?q=orchestrate"

# Get a specific command
echo -e "${BLUE}Getting first command name...${NC}"
FIRST_COMMAND=$(curl -s "$BASE_URL/commands/search?per_page=1" | jq -r '.data[0].name // empty')
if [ -n "$FIRST_COMMAND" ]; then
    test_endpoint "Get command by name: $FIRST_COMMAND" "$BASE_URL/commands/$FIRST_COMMAND"
else
    echo -e "${RED}✗ Could not find any commands${NC}\n"
fi

# Test documentation endpoints
echo -e "${BOLD}4. Documentation Endpoints${NC}\n"
test_endpoint "Search all documentation" "$BASE_URL/docs/search"
test_endpoint "Search docs by query" "$BASE_URL/docs/search?q=architecture"
test_endpoint "Filter docs by category" "$BASE_URL/docs/search?category=protocol"
test_endpoint "Filter docs by tags" "$BASE_URL/docs/search?tags=testing,quality"

# Test global search
echo -e "${BOLD}5. Global Search${NC}\n"
test_endpoint "Global search" "$BASE_URL/search?q=storage"
test_endpoint "Global search with type filter" "$BASE_URL/search?q=test&types=agent,command"
test_endpoint "Global search - missing query param (400)" "$BASE_URL/search" 400

# Test pagination validation
echo -e "${BOLD}6. Pagination Validation${NC}\n"
test_endpoint "Invalid page parameter (400)" "$BASE_URL/agents/search?page=invalid" 400
test_endpoint "Per-page exceeds limit (400)" "$BASE_URL/agents/search?per_page=200" 400

# Performance summary
echo -e "${BOLD}Performance Summary${NC}\n"
echo "Running 10 queries to measure average response time..."

total_time=0
for i in {1..10}; do
    start=$(date +%s%3N)
    curl -s "$BASE_URL/agents/search?per_page=10" > /dev/null
    end=$(date +%s%3N)
    elapsed=$((end - start))
    total_time=$((total_time + elapsed))
done

avg_time=$((total_time / 10))
echo -e "${GREEN}✓ Average response time: ${avg_time}ms${NC}"

if [ $avg_time -lt 500 ]; then
    echo -e "${GREEN}✓ Performance target met (<500ms)${NC}"
else
    echo -e "${RED}✗ Performance target missed (>500ms)${NC}"
fi

echo ""
echo -e "${BOLD}${GREEN}All tests completed!${NC}"
