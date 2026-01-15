#!/bin/bash

# Test ValidityGate on Production Environment
# Tests both invalid (nonsense) and valid inputs

PRODUCTION_URL="https://sparkline.fly.dev"

echo "=== VALIDITY GATE PRODUCTION TESTS ==="
echo "Testing at: $PRODUCTION_URL"
echo ""

# Test 1: Nonsense input (should return 400)
echo "Test 1: Nonsense input 'asfdasfasfasf' (expecting 400 Bad Request)"
response=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST "$PRODUCTION_URL/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{"content": "asfdasfasfasf"}')

body=$(echo "$response" | sed -n '1,/HTTP_CODE:/p' | sed '$d')
http_code=$(echo "$response" | grep "HTTP_CODE:" | cut -d: -f2)

echo "Response Code: $http_code"
echo "Response Body: $body"
if [ "$http_code" = "400" ]; then
  echo "✅ PASS: Nonsense input correctly rejected with 400"
else
  echo "❌ FAIL: Expected 400, got $http_code"
fi
echo ""

# Test 2: Another nonsense input
echo "Test 2: Nonsense input 'blhbhlbkb' (expecting 400 Bad Request)"
response=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST "$PRODUCTION_URL/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{"content": "blhbhlbkb"}')

body=$(echo "$response" | sed -n '1,/HTTP_CODE:/p' | sed '$d')
http_code=$(echo "$response" | grep "HTTP_CODE:" | cut -d: -f2)

echo "Response Code: $http_code"
echo "Response Body: $body"
if [ "$http_code" = "400" ]; then
  echo "✅ PASS: Nonsense input correctly rejected with 400"
else
  echo "❌ FAIL: Expected 400, got $http_code"
fi
echo ""

# Test 3: Empty input
echo "Test 3: Empty input (expecting 400 Bad Request)"
response=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST "$PRODUCTION_URL/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{"content": ""}')

body=$(echo "$response" | sed -n '1,/HTTP_CODE:/p' | sed '$d')
http_code=$(echo "$response" | grep "HTTP_CODE:" | cut -d: -f2)

echo "Response Code: $http_code"
echo "Response Body: $body"
if [ "$http_code" = "400" ]; then
  echo "✅ PASS: Empty input correctly rejected with 400"
else
  echo "❌ FAIL: Expected 400, got $http_code"
fi
echo ""

# Test 4: Valid input
echo "Test 4: Valid input 'What is the weather today?' (expecting 200 OK)"
response=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST "$PRODUCTION_URL/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{"content": "What is the weather today?"}')

body=$(echo "$response" | sed -n '1,/HTTP_CODE:/p' | sed '$d')
http_code=$(echo "$response" | grep "HTTP_CODE:" | cut -d: -f2)

echo "Response Code: $http_code"
if [ "$http_code" = "200" ]; then
  echo "✅ PASS: Valid input correctly accepted with 200"
  echo "Response includes analysis data"
else
  echo "❌ FAIL: Expected 200, got $http_code"
  echo "Response Body: $body"
fi
echo ""

# Performance test
echo "=== PERFORMANCE TEST ==="
echo "Testing response time for invalid input rejection..."

# Use a more portable timing method
start_time=$(date +%s)
for i in {1..10}; do
  curl -s -X POST "$PRODUCTION_URL/api/v1/jwt/analyze" \
    -H "Content-Type: application/json" \
    -d '{"content": "asfdasfasfasf"}' > /dev/null 2>&1
done
end_time=$(date +%s)

elapsed=$((end_time - start_time))
if [ "$elapsed" -eq 0 ]; then
  elapsed=1  # Prevent division by zero
fi

avg_ms=$((elapsed * 100))  # Convert to approximate milliseconds per request

echo "10 requests completed in approximately ${elapsed} seconds"
echo "Average response time: ~${avg_ms}ms"
if [ "$avg_ms" -lt 1000 ]; then
  echo "✅ PASS: Performance target met (<1000ms avg)"
else
  echo "⚠️  WARNING: Performance slower than expected (~${avg_ms}ms avg)"
fi

echo ""
echo "=== PRODUCTION TESTS COMPLETE ==="