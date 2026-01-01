#!/bin/bash

# Start Phoenix server with Vision API configuration
# This script ensures API keys are properly loaded

echo "Starting Sparkline with Vision Analysis enabled..."

# Kill existing Phoenix server if running
echo "Stopping existing server..."
lsof -ti :4002 | xargs kill -9 2>/dev/null || true

# Set environment variables
export VISION_ANALYSIS_ENABLED=true
export ANTHROPIC_API_KEY="${ANTHROPIC_API_KEY:-***REMOVED***}"
export VISION_PROVIDER=anthropic

# Check if API key is set
if [ "$ANTHROPIC_API_KEY" = "***REMOVED***" ] || [ -z "$ANTHROPIC_API_KEY" ]; then
    echo "⚠️  WARNING: ANTHROPIC_API_KEY not set!"
    echo "Please set your API key:"
    echo "  export ANTHROPIC_API_KEY='sk-ant-api03-...' "
    echo "Or edit this file and replace '***REMOVED***' with your actual key"
    echo ""
    echo "Starting in MOCK mode for now..."
else
    echo "✓ ANTHROPIC_API_KEY configured (${ANTHROPIC_API_KEY:0:10}...)"
fi

# Start Phoenix server with proper environment
echo "Starting Phoenix server on port 4002..."
cd /Users/linhnguyen/dev/prismatic-platform/sparkline
mix phx.server