#!/bin/bash
# Test script to verify LiveView to Controller migration for /app route

set -e

echo "========================================"
echo "Testing Controller Migration for /app"
echo "========================================"

echo ""
echo "1. Cleaning and recompiling..."
mix clean
mix compile --warnings-as-errors

echo ""
echo "2. Checking routes..."
echo "Expected: /app -> AppHomeController.index"
mix phx.routes | grep "^.*GET.*\/app[[:space:]]" | head -1

echo ""
echo "3. Starting server and testing..."
echo "Starting Phoenix server..."
echo ""
echo "MANUAL TEST STEPS:"
echo "1. Open browser to http://localhost:4000/app"
echo "2. Check console logs - should NOT see 'MOUNT SparklineWeb.App.HomeLive'"
echo "3. Should see 'APP_HOME' controller logs instead"
echo "4. Fill form and submit with file upload"
echo "5. Check for 'APP_ANALYZE file upload detected' in logs"
echo "6. After result displays, refresh page"
echo "7. Result should be gone (one-shot pattern working)"
echo ""
echo "Expected log patterns:"
echo "- GET /app -> 'APP_HOME displaying result' or no special log"
echo "- POST /app/analyze -> 'APP_ANALYZE file upload detected: filename=...'"
echo "- After redirect -> 'APP_HOME displaying result (one-shot)'"
echo "- On refresh -> No result displayed"
echo ""
echo "Press Ctrl+C to stop server after testing"
echo ""

# Start server (will run until interrupted)
mix phx.server