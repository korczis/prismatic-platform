#!/bin/bash

echo "Testing Swagger UI routes for Prismatic Perimeter"
echo "=================================================="

# Start server in background
echo "Starting server with PRISMATIC_PRODUCT=perimeter..."
PRISMATIC_PRODUCT=perimeter MIX_ENV=dev mix phx.server &
SERVER_PID=$!

# Wait for server to start
echo "Waiting for server to start..."
sleep 20

# Test routes
echo ""
echo "Testing routes:"
echo "---------------"

echo "1. Testing /api/perimeter/docs (original):"
curl -s -I http://localhost:4001/api/perimeter/docs | head -1

echo "2. Testing /api/perimeter/swagger (alias):"
curl -s -I http://localhost:4001/api/perimeter/swagger | head -1

echo "3. Testing /api/perimeter/swaggerui (alias):"
curl -s -I http://localhost:4001/api/perimeter/swaggerui | head -1

echo "4. Testing OpenAPI spec endpoint:"
curl -s -I http://localhost:4001/api/perimeter/openapi | head -1

# Kill server
echo ""
echo "Stopping server..."
kill $SERVER_PID 2>/dev/null

echo "Test complete!"