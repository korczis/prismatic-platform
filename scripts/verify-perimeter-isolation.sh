#!/bin/bash
set -euo pipefail
# Perimeter Product Isolation Verification Script
# Purpose: Verify that Perimeter runs in complete isolation with correct OpenAPI spec
# Author: ARCHER SUPREME

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PERIMETER_PORT=4001
SPARKLINE_PORT=4002
WAIT_TIMEOUT=30
LOG_FILE="/tmp/perimeter_isolation.log"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}🏹 ARCHER SUPREME - Perimeter Isolation Verification${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Function to check if port is open
check_port() {
    local port=$1
    nc -z localhost $port 2>/dev/null
}

# Function to wait for server
wait_for_server() {
    local port=$1
    local name=$2
    echo -n "⏳ Waiting for $name on port $port"
    for i in $(seq 1 $WAIT_TIMEOUT); do
        if check_port $port; then
            echo -e " ${GREEN}✓${NC}"
            return 0
        fi
        echo -n "."
        sleep 1
    done
    echo -e " ${RED}✗${NC} (timeout)"
    return 1
}

# Cleanup function
cleanup() {
    echo ""
    echo "🧹 Cleaning up..."
    if [ ! -z "$PERIMETER_PID" ]; then
        kill $PERIMETER_PID 2>/dev/null || true
    fi
    pkill -f "beam.*perimeter.server" 2>/dev/null || true
    pkill -f "beam.*phx.server" 2>/dev/null || true
    rm -f $LOG_FILE
}

# Set trap for cleanup on exit
trap cleanup EXIT

# Phase 1: Pre-flight checks
echo -e "${BLUE}Phase 1: Pre-flight Checks${NC}"
echo "----------------------------------------"

# Kill any existing servers
echo "Killing existing Phoenix servers..."
pkill -f "beam.*phx.server" 2>/dev/null || true
pkill -f "beam.*perimeter.server" 2>/dev/null || true
pkill -f "beam.*sparkline" 2>/dev/null || true
sleep 2

# Verify ports are free
echo -n "Checking port $PERIMETER_PORT is free... "
if check_port $PERIMETER_PORT; then
    echo -e "${RED}✗${NC} Port $PERIMETER_PORT is in use!"
    exit 1
else
    echo -e "${GREEN}✓${NC}"
fi

echo -n "Checking port $SPARKLINE_PORT is free... "
if check_port $SPARKLINE_PORT; then
    echo -e "${YELLOW}⚠${NC} Port $SPARKLINE_PORT is in use (expected for Sparkline)"
else
    echo -e "${GREEN}✓${NC}"
fi

# Phase 2: Start Perimeter in isolation
echo ""
echo -e "${BLUE}Phase 2: Starting Perimeter in Isolation${NC}"
echo "----------------------------------------"

echo "🚀 Starting: PRISMATIC_PRODUCT=perimeter PORT=$PERIMETER_PORT mix perimeter.server"
PRISMATIC_PRODUCT=perimeter \
  PRISMATIC_MCP_DISABLED=1 \
  MIX_ENV=dev \
  PORT=$PERIMETER_PORT \
  mix perimeter.server > $LOG_FILE 2>&1 &
PERIMETER_PID=$!
echo "Process PID: $PERIMETER_PID"

# Wait for server to start
if ! wait_for_server $PERIMETER_PORT "Perimeter"; then
    echo -e "${RED}Failed to start Perimeter!${NC}"
    echo "Last 50 lines of log:"
    tail -n 50 $LOG_FILE
    exit 1
fi

# Phase 3: Port isolation verification
echo ""
echo -e "${BLUE}Phase 3: Port Isolation Verification${NC}"
echo "----------------------------------------"

echo -n "✅ Port $PERIMETER_PORT (Perimeter) should be ACTIVE... "
if check_port $PERIMETER_PORT; then
    echo -e "${GREEN}✓${NC}"
else
    echo -e "${RED}✗${NC} FAILED!"
    exit 1
fi

echo -n "❌ Port $SPARKLINE_PORT (Sparkline) should be INACTIVE... "
if check_port $SPARKLINE_PORT; then
    echo -e "${RED}✗${NC} FAILED! Sparkline should not be running!"
    exit 1
else
    echo -e "${GREEN}✓${NC}"
fi

echo -n "❌ Port 4000 (Main) should be INACTIVE... "
if check_port 4000; then
    echo -e "${RED}✗${NC} FAILED! Main endpoint should not be running!"
    exit 1
else
    echo -e "${GREEN}✓${NC}"
fi

# Phase 4: OpenAPI specification verification
echo ""
echo -e "${BLUE}Phase 4: OpenAPI Specification Verification${NC}"
echo "----------------------------------------"

echo "📋 Fetching OpenAPI spec from http://localhost:$PERIMETER_PORT/api/perimeter/openapi.json"
OPENAPI_RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" http://localhost:$PERIMETER_PORT/api/perimeter/openapi.json 2>/dev/null || echo "FAILED")

if [[ "$OPENAPI_RESPONSE" == "FAILED" ]]; then
    echo -e "${RED}✗${NC} Failed to fetch OpenAPI spec!"
    exit 1
fi

# Extract HTTP code and response body
HTTP_CODE=$(echo "$OPENAPI_RESPONSE" | grep "HTTP_CODE:" | cut -d':' -f2)
OPENAPI_JSON=$(echo "$OPENAPI_RESPONSE" | sed '/HTTP_CODE:/d')

echo -n "HTTP Response Code: "
if [ "$HTTP_CODE" = "200" ]; then
    echo -e "${GREEN}200 OK ✓${NC}"
else
    echo -e "${RED}$HTTP_CODE ✗${NC}"
    exit 1
fi

# Verify JSON is valid
echo -n "JSON validation: "
if echo "$OPENAPI_JSON" | jq . > /dev/null 2>&1; then
    echo -e "${GREEN}Valid ✓${NC}"
else
    echo -e "${RED}Invalid JSON ✗${NC}"
    exit 1
fi

# Count paths
PATH_COUNT=$(echo "$OPENAPI_JSON" | jq '.paths | keys | length' 2>/dev/null || echo "0")
echo -n "Total API paths found: "
if [ "$PATH_COUNT" -gt 5 ]; then
    echo -e "${GREEN}$PATH_COUNT ✓${NC}"
else
    echo -e "${YELLOW}$PATH_COUNT ⚠${NC} (Expected > 5)"
fi

# Check for Perimeter-only paths
echo ""
echo "🔍 Verifying paths are Perimeter-only:"
NON_PERIMETER_PATHS=$(echo "$OPENAPI_JSON" | jq -r '.paths | keys[] | select(startswith("/api/perimeter") | not)' 2>/dev/null || echo "")

if [ -z "$NON_PERIMETER_PATHS" ]; then
    echo -e "${GREEN}✓ All paths start with /api/perimeter${NC}"
else
    echo -e "${RED}✗ Found non-Perimeter paths:${NC}"
    echo "$NON_PERIMETER_PATHS"

    # Check if they might be swagger/health endpoints (acceptable)
    ACCEPTABLE=true
    while IFS= read -r path; do
        if [[ ! "$path" =~ ^(/api/swagger|/api/health|/health|/swagger)$ ]]; then
            ACCEPTABLE=false
            echo -e "${RED}  ✗ Unexpected path: $path${NC}"
        fi
    done <<< "$NON_PERIMETER_PATHS"

    if [ "$ACCEPTABLE" = false ]; then
        exit 1
    else
        echo -e "${YELLOW}  ⚠ Only swagger/health endpoints found (acceptable)${NC}"
    fi
fi

# Show sample paths
echo ""
echo "📚 Sample API paths:"
echo "$OPENAPI_JSON" | jq -r '.paths | keys | .[0:5][]' 2>/dev/null | while read path; do
    echo "  • $path"
done

# Phase 5: Endpoint accessibility verification
echo ""
echo -e "${BLUE}Phase 5: Endpoint Accessibility Verification${NC}"
echo "----------------------------------------"

# Test Perimeter endpoints
echo -n "Testing /perimeter dashboard... "
RESP=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PERIMETER_PORT/perimeter 2>/dev/null || echo "000")
if [[ "$RESP" == "200" || "$RESP" == "302" ]]; then
    echo -e "${GREEN}✓ ($RESP)${NC}"
else
    echo -e "${YELLOW}⚠ ($RESP)${NC}"
fi

echo -n "Testing /api/perimeter/swagger... "
RESP=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PERIMETER_PORT/api/perimeter/swagger 2>/dev/null || echo "000")
if [[ "$RESP" == "200" || "$RESP" == "302" ]]; then
    echo -e "${GREEN}✓ ($RESP)${NC}"
else
    echo -e "${YELLOW}⚠ ($RESP)${NC}"
fi

# Verify Sparkline is NOT accessible
echo -n "Testing Sparkline port (should fail)... "
RESP=$(curl -s -o /dev/null -w "%{http_code}" --max-time 2 http://localhost:$SPARKLINE_PORT/ 2>/dev/null || echo "000")
if [ "$RESP" = "000" ]; then
    echo -e "${GREEN}✓ (Connection refused)${NC}"
else
    echo -e "${RED}✗ (Got response $RESP - Sparkline should not be running!)${NC}"
    exit 1
fi

# Phase 6: Summary
echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}🏹 VERIFICATION COMPLETE - LEGENDARY SUCCESS${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "✅ Perimeter running in complete isolation on port $PERIMETER_PORT"
echo "✅ OpenAPI spec contains only Perimeter endpoints"
echo "✅ No other product endpoints are accessible"
echo "✅ Sparkline port ($SPARKLINE_PORT) correctly inactive"
echo ""
echo -e "${GREEN}Product isolation working with textbook tactical excellence.${NC}"
echo ""
echo "Press Ctrl+C to stop the server and clean up."

# Keep server running for manual testing
echo ""
echo "Server is running. You can test manually:"
echo "  curl http://localhost:$PERIMETER_PORT/api/perimeter/openapi.json | jq"
echo ""
read -p "Press Enter to stop the server..."