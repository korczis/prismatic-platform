#!/bin/bash
set -euo pipefail
# Quick Perimeter isolation test

echo "🏹 ARCHER SUPREME - Quick Perimeter Test"
echo "========================================="
echo ""

# Clean up
echo "Killing any existing servers..."
pkill -f "beam" 2>/dev/null || true
sleep 2

# Start Perimeter
echo "Starting Perimeter on port 4001..."
echo ""

# Set environment and start in background
PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 MIX_ENV=dev PORT=4001 mix perimeter.server &
PID=$!

echo "Server PID: $PID"
echo "Waiting for server to start..."

# Wait for server
for i in {1..30}; do
    if nc -z localhost 4001 2>/dev/null; then
        echo "✅ Server is up!"
        break
    fi
    echo -n "."
    sleep 1
done

echo ""
echo "Testing endpoints:"
echo ""

# Test OpenAPI
echo -n "Testing OpenAPI spec... "
CODE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:4001/api/perimeter/openapi.json 2>/dev/null)
if [ "$CODE" = "200" ]; then
    echo "✅ 200 OK"

    # Get path count
    COUNT=$(curl -s http://localhost:4001/api/perimeter/openapi.json 2>/dev/null | jq '.paths | keys | length')
    echo "  - Found $COUNT API paths"

    # Check for non-perimeter paths
    NON_PERIMETER=$(curl -s http://localhost:4001/api/perimeter/openapi.json 2>/dev/null | jq -r '.paths | keys[] | select(startswith("/api/perimeter") | not)')
    if [ -z "$NON_PERIMETER" ]; then
        echo "  - ✅ All paths are Perimeter-only"
    else
        echo "  - ⚠️ Found non-Perimeter paths:"
        echo "$NON_PERIMETER" | sed 's/^/    /'
    fi
else
    echo "❌ Got $CODE"
fi

# Test Sparkline port (should fail)
echo -n "Testing Sparkline port 4002 (should fail)... "
if nc -z localhost 4002 2>/dev/null; then
    echo "❌ Port is active (should not be!)"
else
    echo "✅ Connection refused (correct)"
fi

echo ""
echo "Press Ctrl+C to stop the server"
wait $PID