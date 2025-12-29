#!/bin/bash

# Development-only backend testing script
# This enables auth bypass for testing without API keys

echo "🚀 Starting Sparkline backend in DEV BYPASS mode..."
echo ""
echo "⚠️  WARNING: This is for development testing ONLY!"
echo "   The API will accept requests without authentication."
echo ""

# Set environment variables for dev bypass
export SPARKLINE_DEV_BYPASS_AUTH=true
export MIX_ENV=dev
export PORT=4000

echo "📝 Environment settings:"
echo "  - SPARKLINE_DEV_BYPASS_AUTH=true (bypass enabled)"
echo "  - MIX_ENV=dev"
echo "  - PORT=4000"
echo ""

echo "🔨 Compiling application..."
mix compile

echo ""
echo "🚀 Starting server on http://localhost:4000"
echo ""
echo "📋 Test with this curl command:"
echo ""
echo 'curl -X POST http://localhost:4000/api/v1/analyze \'
echo '  -H "Content-Type: application/json" \'
echo '  -d '"'"'{"content": "Test content for analysis", "mode": "pro"}'"'"''
echo ""
echo "Press Ctrl+C to stop the server"
echo "----------------------------------------"
echo ""

# Start the Phoenix server
mix phx.server