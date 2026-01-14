#!/bin/bash

echo "Testing vision analysis with trait analysis fix..."

# Start the server in background
echo "Starting Phoenix server..."
mix phx.server &
SERVER_PID=$!

# Wait for server to start
sleep 5

# Test image-only analysis (this was causing the crash)
echo ""
echo "Testing image-only analysis (should not crash trait analysis)..."
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "input_type": "image",
    "image_url": "https://images.unsplash.com/photo-1506905925346-21bda4d32df4?w=800",
    "mode": "CORE"
  }' | jq '.'

echo ""
echo "Check server logs above for any 'Trait analysis failed' warnings"

# Clean up
kill $SERVER_PID
wait $SERVER_PID 2>/dev/null

echo "Test complete!"