#!/bin/bash

# Load environment variables
if [ -f .env ]; then
    echo "✅ Loading .env file..."
    source .env
else
    echo "❌ .env file not found!"
    exit 1
fi

# Verify API key is loaded
if [ -z "$ANTHROPIC_API_KEY" ]; then
    echo "❌ ANTHROPIC_API_KEY not set!"
    exit 1
else
    echo "✅ ANTHROPIC_API_KEY loaded: ${ANTHROPIC_API_KEY:0:20}..."
fi

# Verify provider
echo "✅ VISION_PROVIDER: $VISION_PROVIDER"
echo "✅ VISION_ALLOW_MOCK: $VISION_ALLOW_MOCK"

# Start server
echo "🚀 Starting Phoenix server with Claude Vision API..."
iex -S mix phx.server
