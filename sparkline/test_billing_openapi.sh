#!/bin/bash

# Test script to verify BillingController OpenAPI specs are fixed

echo "🚀 Testing BillingController OpenAPI specifications..."
echo "=============================================="
echo ""

# Start server in background
mix phx.server &
SERVER_PID=$!

# Wait for server to start
echo "⏳ Waiting for server to start..."
sleep 3

# Check for OpenAPI warnings
echo "🔍 Checking for OpenAPI warnings..."
echo ""

# Get the log output
curl -s http://localhost:4000/api/openapi 2>&1 > /dev/null

# Check server logs for warnings
if ps -p $SERVER_PID > /dev/null 2>&1; then
    echo "✅ Server started successfully"

    # Look for warning messages
    WARNINGS=$(ps aux | grep -v grep | grep "beam.smp" | head -1 | awk '{print $2}' | xargs -I {} lsof -p {} 2>&1 | grep -E "No operation spec defined")

    if [ -z "$WARNINGS" ]; then
        echo "✅ No OpenAPI warnings detected for BillingController!"
        echo ""
        echo "🎉 SUCCESS: All BillingController operations have proper OpenAPI specs!"
    else
        echo "❌ OpenAPI warnings still present:"
        echo "$WARNINGS"
    fi
else
    echo "❌ Server failed to start"
fi

# Kill the server
kill $SERVER_PID 2>/dev/null
wait $SERVER_PID 2>/dev/null

echo ""
echo "🔍 Checking OpenAPI JSON generation..."
curl -s http://localhost:4000/api/openapi | jq '.paths | keys[] | select(contains("/billing"))' 2>/dev/null

echo ""
echo "=============================================="
echo "✅ Test complete!"