#!/bin/bash
set -e

echo "Starting API server with MCP disabled..."

# Start the server in background
cd apps/prismatic_api
export PRISMATIC_MCP_DISABLED=true
export STUB_MODE=true

# Start server in background
mix phx.server > /tmp/api_server.log 2>&1 &
SERVER_PID=$!

echo "Server PID: $SERVER_PID"

# Wait for server to be ready
echo "Waiting for server to start..."
sleep 8

# Test health endpoint
echo "Testing health endpoint..."
if curl -s http://localhost:4004/api/v1/health | jq .; then
    echo "✅ Health endpoint is working!"
else
    echo "❌ Health endpoint failed"
fi

# Test endpoints discovery
echo "Testing endpoints discovery..."
if curl -s http://localhost:4004/api/v1/endpoints | head -5; then
    echo "✅ Endpoints discovery is working!"
else
    echo "❌ Endpoints discovery failed"
fi

# Stop the server
echo "Stopping server..."
kill $SERVER_PID 2>/dev/null || true

echo "Done!"