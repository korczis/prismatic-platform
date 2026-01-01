#!/bin/bash
# Sparkline Dev Console Starter
# Starts Phoenix server on port 4000 with Anthropic Vision enabled

export PORT=4000
export ANTHROPIC_API_KEY="***REMOVED***"
export DEV_CONSOLE_ENABLED="true"
export VISION_ANALYSIS_ENABLED="true"

echo "🚀 Starting Sparkline Dev Console on port 4000..."
echo "✅ Anthropic Vision Provider: ENABLED"
echo "✅ Dev Console: ENABLED"
echo ""
echo "📍 Access at: http://localhost:4000/dev/sparkline_console"
echo ""

iex -S mix phx.server
