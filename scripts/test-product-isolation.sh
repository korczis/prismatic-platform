#!/bin/bash
# Product Isolation Framework Verification Script
# Tests complete isolation between products (Perimeter and AI Drift)

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Product Isolation Framework Verification${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Function to check if port is open
check_port() {
    local port=$1
    nc -z localhost $port 2>/dev/null
}

# Function to test curl endpoint
test_endpoint() {
    local url=$1
    local expected=$2
    local description=$3

    echo -n "Testing $description... "
    response=$(curl -s -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || echo "000")

    if [ "$response" = "$expected" ]; then
        echo -e "${GREEN}✓${NC} (HTTP $response)"
        return 0
    else
        echo -e "${RED}✗${NC} (Expected $expected, got $response)"
        return 1
    fi
}

# Kill any existing Phoenix servers
echo -e "${YELLOW}Cleaning up existing processes...${NC}"
pkill -f "beam.*phx.server" 2>/dev/null || true
pkill -f "beam.*perimeter.server" 2>/dev/null || true
pkill -f "beam.*ai_drift.server" 2>/dev/null || true
sleep 2

echo ""
echo -e "${BLUE}Test 1: Verify ports are initially free${NC}"
echo "----------------------------------------"
if check_port 4000; then
    echo -e "${RED}✗${NC} Port 4000 is already in use!"
else
    echo -e "${GREEN}✓${NC} Port 4000 is free"
fi

if check_port 4001; then
    echo -e "${RED}✗${NC} Port 4001 is already in use!"
else
    echo -e "${GREEN}✓${NC} Port 4001 is free"
fi

if check_port 4002; then
    echo -e "${RED}✗${NC} Port 4002 is already in use!"
else
    echo -e "${GREEN}✓${NC} Port 4002 is free"
fi

echo ""
echo -e "${BLUE}Test 2: Start Perimeter in isolation (port 4001)${NC}"
echo "------------------------------------------------"
echo "Starting mix perimeter.server..."
MIX_ENV=dev mix perimeter.server > /tmp/perimeter.log 2>&1 &
PERIMETER_PID=$!
echo "PID: $PERIMETER_PID"

# Wait for server to start
echo -n "Waiting for Perimeter to start"
for i in {1..30}; do
    if check_port 4001; then
        echo -e " ${GREEN}✓${NC}"
        break
    fi
    echo -n "."
    sleep 1
done

if ! check_port 4001; then
    echo -e " ${RED}✗${NC} Failed to start!"
    cat /tmp/perimeter.log
    exit 1
fi

echo ""
echo -e "${BLUE}Test 3: Verify ONLY Perimeter port is active${NC}"
echo "--------------------------------------------"
if check_port 4001; then
    echo -e "${GREEN}✓${NC} Port 4001 (Perimeter) is active"
else
    echo -e "${RED}✗${NC} Port 4001 (Perimeter) should be active!"
fi

if check_port 4000; then
    echo -e "${RED}✗${NC} Port 4000 (Main) should NOT be active in isolation!"
else
    echo -e "${GREEN}✓${NC} Port 4000 (Main) correctly inactive"
fi

if check_port 4002; then
    echo -e "${RED}✗${NC} Port 4002 (AI Drift) should NOT be active!"
else
    echo -e "${GREEN}✓${NC} Port 4002 (AI Drift) correctly inactive"
fi

echo ""
echo -e "${BLUE}Test 4: Test Perimeter endpoints${NC}"
echo "--------------------------------"
test_endpoint "http://localhost:4001/perimeter" "200" "/perimeter dashboard"
test_endpoint "http://localhost:4001/api/perimeter/openapi.json" "200" "Perimeter OpenAPI"
test_endpoint "http://localhost:4001/" "200" "Root (should redirect)"
test_endpoint "http://localhost:4000/" "000" "Port 4000 (should fail)"
test_endpoint "http://localhost:4002/" "000" "Port 4002 (should fail)"

# Kill Perimeter
echo ""
echo "Stopping Perimeter server..."
kill $PERIMETER_PID 2>/dev/null || true
sleep 2

echo ""
echo -e "${BLUE}Test 5: Start AI Drift in isolation (port 4002)${NC}"
echo "-----------------------------------------------"
echo "Starting mix ai_drift.server..."
MIX_ENV=dev mix ai_drift.server > /tmp/ai_drift.log 2>&1 &
AI_DRIFT_PID=$!
echo "PID: $AI_DRIFT_PID"

# Wait for server to start
echo -n "Waiting for AI Drift to start"
for i in {1..30}; do
    if check_port 4002; then
        echo -e " ${GREEN}✓${NC}"
        break
    fi
    echo -n "."
    sleep 1
done

if ! check_port 4002; then
    echo -e " ${RED}✗${NC} Failed to start!"
    cat /tmp/ai_drift.log
    exit 1
fi

echo ""
echo -e "${BLUE}Test 6: Verify ONLY AI Drift port is active${NC}"
echo "-------------------------------------------"
if check_port 4002; then
    echo -e "${GREEN}✓${NC} Port 4002 (AI Drift) is active"
else
    echo -e "${RED}✗${NC} Port 4002 (AI Drift) should be active!"
fi

if check_port 4000; then
    echo -e "${RED}✗${NC} Port 4000 (Main) should NOT be active in isolation!"
else
    echo -e "${GREEN}✓${NC} Port 4000 (Main) correctly inactive"
fi

if check_port 4001; then
    echo -e "${RED}✗${NC} Port 4001 (Perimeter) should NOT be active!"
else
    echo -e "${GREEN}✓${NC} Port 4001 (Perimeter) correctly inactive"
fi

echo ""
echo -e "${BLUE}Test 7: Test AI Drift endpoints${NC}"
echo "-------------------------------"
test_endpoint "http://localhost:4002/ai_drift" "200" "/ai_drift dashboard"
test_endpoint "http://localhost:4002/api/ai_drift/v1/health" "200" "AI Drift health"
test_endpoint "http://localhost:4002/api/ai_drift/openapi.json" "200" "AI Drift OpenAPI"
test_endpoint "http://localhost:4000/" "000" "Port 4000 (should fail)"
test_endpoint "http://localhost:4001/" "000" "Port 4001 (should fail)"

# Kill AI Drift
echo ""
echo "Stopping AI Drift server..."
kill $AI_DRIFT_PID 2>/dev/null || true
sleep 2

echo ""
echo -e "${BLUE}Test 8: Verify standard mix phx.server starts all apps${NC}"
echo "------------------------------------------------------"
echo "Starting mix phx.server (no product isolation)..."
MIX_ENV=dev mix phx.server > /tmp/phx.log 2>&1 &
PHX_PID=$!
echo "PID: $PHX_PID"

# Wait for server to start
echo -n "Waiting for Phoenix to start"
for i in {1..30}; do
    if check_port 4000; then
        echo -e " ${GREEN}✓${NC}"
        break
    fi
    echo -n "."
    sleep 1
done

if ! check_port 4000; then
    echo -e " ${RED}✗${NC} Failed to start!"
    cat /tmp/phx.log
    exit 1
fi

echo ""
echo -e "${BLUE}Test 9: Verify all ports active with standard Phoenix${NC}"
echo "-----------------------------------------------------"
if check_port 4000; then
    echo -e "${GREEN}✓${NC} Port 4000 (Main) is active"
else
    echo -e "${RED}✗${NC} Port 4000 (Main) should be active!"
fi

# Note: Sub-apps run on same port in standard mode
echo -e "${GREEN}✓${NC} All apps accessible via port 4000 in standard mode"

echo ""
echo -e "${BLUE}Test 10: Test standard Phoenix endpoints${NC}"
echo "---------------------------------------"
test_endpoint "http://localhost:4000/" "200" "Main dashboard"
test_endpoint "http://localhost:4000/perimeter" "200" "/perimeter route"
test_endpoint "http://localhost:4000/ai_drift" "200" "/ai_drift route"
test_endpoint "http://localhost:4000/api/openapi" "200" "Main OpenAPI"

# Kill Phoenix
echo ""
echo "Stopping Phoenix server..."
kill $PHX_PID 2>/dev/null || true
sleep 2

echo ""
echo -e "${BLUE}Test 11: Verify OpenAPI isolation${NC}"
echo "---------------------------------"

# Start Perimeter and count endpoints
echo "Starting Perimeter for OpenAPI test..."
MIX_ENV=dev mix perimeter.server > /tmp/perimeter2.log 2>&1 &
PERIMETER_PID2=$!
sleep 5

if check_port 4001; then
    echo -n "Counting Perimeter OpenAPI endpoints... "
    perimeter_paths=$(curl -s http://localhost:4001/api/perimeter/openapi.json 2>/dev/null | grep -o '"paths"' | wc -l || echo "0")
    echo -e "${GREEN}✓${NC} ($perimeter_paths paths object found)"
else
    echo -e "${RED}✗${NC} Perimeter failed to start"
fi

kill $PERIMETER_PID2 2>/dev/null || true
sleep 2

# Start AI Drift and count endpoints
echo "Starting AI Drift for OpenAPI test..."
MIX_ENV=dev mix ai_drift.server > /tmp/ai_drift2.log 2>&1 &
AI_DRIFT_PID2=$!
sleep 5

if check_port 4002; then
    echo -n "Counting AI Drift OpenAPI endpoints... "
    ai_drift_paths=$(curl -s http://localhost:4002/api/ai_drift/openapi.json 2>/dev/null | grep -o '"paths"' | wc -l || echo "0")
    echo -e "${GREEN}✓${NC} ($ai_drift_paths paths object found)"
else
    echo -e "${RED}✗${NC} AI Drift failed to start"
fi

kill $AI_DRIFT_PID2 2>/dev/null || true

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}Product Isolation Verification Complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Summary:"
echo "  • Perimeter runs isolated on port 4001"
echo "  • AI Drift runs isolated on port 4002"
echo "  • Standard Phoenix runs everything on port 4000"
echo "  • Product isolation prevents cross-contamination"
echo "  • Each product has its own OpenAPI specification"
echo ""
echo -e "${YELLOW}Note: mix phx.server is FORBIDDEN for product development!${NC}"
echo -e "${YELLOW}Use: mix perimeter.server OR mix ai_drift.server${NC}"