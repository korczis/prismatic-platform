#!/bin/bash

# Local test script for CORS configuration

echo "==================================="
echo "LOCAL CORS CONFIGURATION TEST"
echo "==================================="
echo ""

# Start server in background with staging environment
echo "Starting server in staging mode..."
ENVIRONMENT=staging PHX_HOST=sparkline-staging.fly.dev mix phx.server &
SERVER_PID=$!

# Wait for server to start
echo "Waiting for server to start..."
sleep 5

# Test CORS for api.viral.expert
echo ""
echo "Testing CORS headers for api.viral.expert..."
echo "---------------------------------------------"

# Test OPTIONS preflight
echo "1. Testing OPTIONS preflight:"
curl -s -X OPTIONS http://localhost:4000/api/openapi \
    -H "Origin: https://api.viral.expert" \
    -H "Access-Control-Request-Method: GET" \
    -H "Access-Control-Request-Headers: content-type" \
    -I | grep -i "access-control" || echo "No CORS headers found"

echo ""
echo "2. Testing GET with origin:"
curl -s -X GET http://localhost:4000/api/openapi \
    -H "Origin: https://api.viral.expert" \
    -I | grep -i "access-control" || echo "No CORS headers found"

# Test server generation
echo ""
echo "3. Testing OpenAPI spec server URLs:"
echo "------------------------------------"
curl -s http://localhost:4000/api/openapi \
    -H "Host: api.viral.expert" | \
    grep -o '"url":"[^"]*"' | head -3

# Clean up
echo ""
echo "Cleaning up..."
kill $SERVER_PID 2>/dev/null

echo ""
echo "Test complete!"