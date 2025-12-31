#!/bin/bash
# Test the Sparkline Dev Console
# This script sets up the environment and starts the Phoenix server with the dev console enabled

set -e

echo "=============================================="
echo "Starting Sparkline Dev Console Test Environment"
echo "=============================================="

# Ensure we're in the sparkline directory
cd "$(dirname "$0")/.."

# Check if we're in dev environment
if [ "$MIX_ENV" != "dev" ] && [ "$MIX_ENV" != "" ]; then
    echo "Warning: MIX_ENV is set to $MIX_ENV. Dev console only works in dev mode."
    echo "Unsetting MIX_ENV..."
    unset MIX_ENV
fi

# Set the required environment variable
export DEV_CONSOLE_ENABLED=true

echo ""
echo "Configuration:"
echo "  - MIX_ENV: dev (default)"
echo "  - DEV_CONSOLE_ENABLED: $DEV_CONSOLE_ENABLED"
echo ""

# Get dependencies and compile
echo "Installing dependencies..."
mix deps.get

echo "Compiling..."
mix compile

# Setup database if needed
echo "Setting up database..."
mix ecto.create 2>/dev/null || true
mix ecto.migrate

echo ""
echo "=============================================="
echo "🚀 Starting Phoenix Server..."
echo "=============================================="
echo ""
echo "Dev Console will be available at:"
echo "  http://localhost:4002/dev/sparkline_console"
echo ""
echo "Press Ctrl+C to stop the server"
echo "=============================================="
echo ""

# Start the Phoenix server
mix phx.server