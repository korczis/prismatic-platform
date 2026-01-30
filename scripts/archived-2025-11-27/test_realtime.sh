#!/bin/bash
set -Eeuo pipefail

echo "🚀 Testing Real-Time Updates..."
echo ""

# Test MCP event
echo "1️⃣  Broadcasting MCP event..."
curl -s -X POST http://localhost:4000/api/mcp/pub \
  -H "Content-Type: application/json" \
  -H "X-MCP-API-Key: test" \
  -d '{
    "topic": "mcp:broadcast",
    "event_type": "test_event",
    "data": {
      "message": "🏹 Real-time test from ARCHER SUPREME",
      "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }
  }' 2>/dev/null || echo "   ℹ️  MCP API requires authentication (expected)"

echo ""
echo "2️⃣  Test complete - Check your browser:"
echo "   • http://localhost:4000/mcp"
echo "   • http://localhost:4000/blackboard"
echo ""
