#!/bin/bash

# Test CORS headers for Lovable app domains

echo "=== Testing CORS for Lovable App Domains ==="
echo ""

# Start the server in the background if not running
echo "Ensure server is running on port 4002..."
echo ""

# Test 1: lovable.app main domain
echo "1. Testing lovable.app domain:"
curl -I -X OPTIONS http://localhost:4002/api/v1/analyze \
  -H "Origin: https://lovable.app" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: Content-Type" 2>/dev/null | grep -i "access-control"
echo ""

# Test 2: id-preview.lovable.app subdomain
echo "2. Testing id-preview.lovable.app:"
curl -I -X OPTIONS http://localhost:4002/api/v1/analyze \
  -H "Origin: https://id-preview.lovable.app" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: Content-Type" 2>/dev/null | grep -i "access-control"
echo ""

# Test 3: Random subdomain on lovable.app
echo "3. Testing random subdomain (test-123.lovable.app):"
curl -I -X OPTIONS http://localhost:4002/api/v1/analyze \
  -H "Origin: https://test-123.lovable.app" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: Content-Type" 2>/dev/null | grep -i "access-control"
echo ""

# Test 4: lovableproject.com domain (should still work)
echo "4. Testing lovableproject.com (existing support):"
curl -I -X OPTIONS http://localhost:4002/api/v1/analyze \
  -H "Origin: https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: Content-Type" 2>/dev/null | grep -i "access-control"
echo ""

# Test 5: Invalid origin (should not have CORS headers)
echo "5. Testing invalid origin (should have no allow-origin header):"
curl -I -X OPTIONS http://localhost:4002/api/v1/analyze \
  -H "Origin: https://evil-site.com" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: Content-Type" 2>/dev/null | grep -i "access-control-allow-origin"
echo "(No allow-origin header expected above)"
echo ""

echo "=== CORS Test Complete ==="