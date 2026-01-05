#!/bin/bash

# Test the /app/analyze endpoint with image upload and URL

echo "Testing /app/analyze endpoint..."
echo "================================"

# Test 1: Text only
echo -e "\n1. Testing text-only analysis..."
curl -X POST http://localhost:4000/app/analyze \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "content=Test post about AI&platform=x&_csrf_token=test" \
  -c cookies.txt \
  -v 2>&1 | grep -E "< HTTP|Location"

# Test 2: With image URL
echo -e "\n2. Testing with image URL..."
curl -X POST http://localhost:4000/app/analyze \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "content=Beautiful sunset&platform=instagram&image_url=https://example.com/sunset.jpg&_csrf_token=test" \
  -c cookies.txt \
  -v 2>&1 | grep -E "< HTTP|Location"

# Test 3: With file upload (multipart)
echo -e "\n3. Testing with file upload..."
# Create a small test image
echo "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==" | base64 -d > test.png

curl -X POST http://localhost:4000/app/analyze \
  -F "content=Check out this image" \
  -F "platform=x" \
  -F "image=@test.png" \
  -F "_csrf_token=test" \
  -c cookies.txt \
  -v 2>&1 | grep -E "< HTTP|Location|Content-Type"

rm -f test.png cookies.txt

echo -e "\n================================"
echo "Test complete!"