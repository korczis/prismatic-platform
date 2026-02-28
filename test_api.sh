#!/bin/bash

# Test health endpoint
echo "Testing health endpoint..."
curl -s http://localhost:4000/health.json 2>/dev/null || echo "Health endpoint not available"

# Test beacon endpoint (should fail with auth)
echo -e "\n\nTesting beacon endpoint without auth..."
curl -s -X POST http://localhost:4000/api/beacon \
  -H "Content-Type: application/json" \
  -d '{"visitor_id":"test","event_type":"pageview"}' 2>/dev/null || echo "Beacon endpoint requires auth"

echo -e "\n\nAPI Test Complete"
