#\!/bin/bash

echo "Testing Sparkline Canonical Contract on Staging"
echo "=============================================="
echo ""

# Test 1: Production mode (no debug)
echo "1. Testing Production Mode (canonical only):"
echo "---------------------------------------------"
curl -X POST https://sparkline-staging.fly.dev/api/sparkline/analyze \
  -H "Content-Type: application/json" \
  -d "{\"text\": \"Test canonical contract implementation\", \"mode\": \"core\"}" \
  -s | python3 -m json.tool

echo ""
echo ""

# Test 2: Debug mode (with legacy fields)  
echo "2. Testing Debug Mode (with legacy fields):"
echo "--------------------------------------------"
curl -X POST "https://sparkline-staging.fly.dev/api/sparkline/analyze?debug=true" \
  -H "Content-Type: application/json" \
  -d "{\"text\": \"Test debug mode with legacy fields\", \"mode\": \"core\"}" \
  -s | python3 -m json.tool
