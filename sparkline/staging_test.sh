#!/bin/bash

# Test script for staging crash fix
# This reproduces the image-only input that would cause String.length crash

echo "Testing image-only input (no content field)..."

# Test 1: Image-only request without content field (what crashed before)
echo -e "\n1. Image-only without content field:"
curl -X POST https://prismatic-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "image_url": "https://example.com/test-image.jpg",
    "platform": "instagram"
  }' \
  -w "\nHTTP Status: %{http_code}\n"

# Test 2: Image-only with explicit null content (also would crash)
echo -e "\n2. Image-only with null content:"
curl -X POST https://prismatic-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": null,
    "image_url": "https://example.com/test-image.jpg",
    "platform": "instagram"
  }' \
  -w "\nHTTP Status: %{http_code}\n"

# Test 3: Image-only with empty string content (should work)
echo -e "\n3. Image-only with empty string content:"
curl -X POST https://prismatic-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "",
    "image_url": "https://example.com/test-image.jpg",
    "platform": "instagram"
  }' \
  -w "\nHTTP Status: %{http_code}\n"

# Test 4: Normal text+image (should work fine)
echo -e "\n4. Combined text and image:"
curl -X POST https://prismatic-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "Check out this amazing sunset!",
    "image_url": "https://example.com/sunset.jpg",
    "platform": "instagram"
  }' \
  -w "\nHTTP Status: %{http_code}\n"

# Test 5: Text-only (should work fine)
echo -e "\n5. Text-only content:"
curl -X POST https://prismatic-staging.fly.dev/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer YOUR_API_KEY" \
  -d '{
    "content": "This is a test post about AI and technology",
    "platform": "x"
  }' \
  -w "\nHTTP Status: %{http_code}\n"