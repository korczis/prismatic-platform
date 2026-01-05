#!/bin/bash

echo "Testing CORS for Lovable domains..."
echo

# Test lovable.dev domain
echo "Testing lovable.dev:"
curl -H "Origin: https://app.lovable.dev" \
     -H "Access-Control-Request-Method: POST" \
     -H "Access-Control-Request-Headers: Content-Type" \
     -X OPTIONS \
     http://localhost:4002/api/v1/analyze \
     -I 2>/dev/null | grep -i "access-control"

echo
echo "Testing lovableproject.com preview domain:"
# Test lovableproject.com domain
curl -H "Origin: https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com" \
     -H "Access-Control-Request-Method: POST" \
     -H "Access-Control-Request-Headers: Content-Type" \
     -X OPTIONS \
     http://localhost:4002/api/v1/analyze \
     -I 2>/dev/null | grep -i "access-control"

echo
echo "Testing random lovableproject.com subdomain:"
# Test any lovableproject.com subdomain
curl -H "Origin: https://test-preview.lovableproject.com" \
     -H "Access-Control-Request-Method: POST" \
     -H "Access-Control-Request-Headers: Content-Type" \
     -X OPTIONS \
     http://localhost:4002/api/v1/analyze \
     -I 2>/dev/null | grep -i "access-control"

echo
echo "Testing blocked domain (should have no CORS headers):"
# Test blocked domain
curl -H "Origin: https://malicious-site.com" \
     -H "Access-Control-Request-Method: POST" \
     -H "Access-Control-Request-Headers: Content-Type" \
     -X OPTIONS \
     http://localhost:4002/api/v1/analyze \
     -I 2>/dev/null | grep -i "access-control" || echo "No CORS headers (as expected)"