#!/bin/bash

# Test script for Cloudinary gateway integration
# This script tests the gateway with various configurations

set -e

echo "================================================"
echo "Cloudinary Gateway Integration Test"
echo "================================================"
echo ""

# Set test configuration
export CLOUDINARY_CLOUD_NAME="demo"  # Use Cloudinary's demo cloud for testing
export CLOUDINARY_GATEWAY_ENABLED="true"
export CLOUDINARY_SECURE="true"
export CLOUDINARY_TRANSFORMATIONS="w_2048,f_auto,q_auto"

echo "Configuration:"
echo "- CLOUDINARY_CLOUD_NAME: $CLOUDINARY_CLOUD_NAME"
echo "- CLOUDINARY_GATEWAY_ENABLED: $CLOUDINARY_GATEWAY_ENABLED"
echo "- CLOUDINARY_SECURE: $CLOUDINARY_SECURE"
echo "- CLOUDINARY_TRANSFORMATIONS: $CLOUDINARY_TRANSFORMATIONS"
echo ""

# Test URLs
TEST_URL_1="https://images.unsplash.com/photo-1506905925346-21bda4d32df4"
TEST_URL_2="https://upload.wikimedia.org/wikipedia/commons/thumb/e/ec/Mona_Lisa%2C_by_Leonardo_da_Vinci%2C_from_C2RMF_retouched.jpg/687px-Mona_Lisa%2C_by_Leonardo_da_Vinci%2C_from_C2RMF_retouched.jpg"

echo "Test 1: Image URL with Cloudinary gateway enabled"
echo "URL: $TEST_URL_1"
echo ""

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "{
    \"image_url\": \"$TEST_URL_1\",
    \"platform\": \"instagram\"
  }" | jq '.'

echo ""
echo "================================================"
echo ""

echo "Test 2: URL with special characters"
echo "URL: $TEST_URL_2"
echo ""

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "{
    \"image_url\": \"$TEST_URL_2\",
    \"platform\": \"linkedin\"
  }" | jq '.'

echo ""
echo "================================================"
echo ""

echo "Test 3: Combined text + image with gateway"
echo ""

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "{
    \"content\": \"Check out this amazing mountain view!\",
    \"image_url\": \"$TEST_URL_1\",
    \"platform\": \"instagram\"
  }" | jq '.'

echo ""
echo "================================================"
echo ""

echo "Test 4: Gateway disabled (direct fetch)"
export CLOUDINARY_GATEWAY_ENABLED="false"
echo "CLOUDINARY_GATEWAY_ENABLED: $CLOUDINARY_GATEWAY_ENABLED"
echo ""

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "{
    \"image_url\": \"$TEST_URL_1\",
    \"platform\": \"instagram\"
  }" | jq '.'

echo ""
echo "================================================"
echo ""

echo "Test 5: Gateway enabled but cloud name missing (should fail)"
export CLOUDINARY_GATEWAY_ENABLED="true"
unset CLOUDINARY_CLOUD_NAME
echo "CLOUDINARY_GATEWAY_ENABLED: $CLOUDINARY_GATEWAY_ENABLED"
echo "CLOUDINARY_CLOUD_NAME: (unset)"
echo ""

curl -X POST http://localhost:4002/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "{
    \"image_url\": \"$TEST_URL_1\",
    \"platform\": \"instagram\"
  }" | jq '.'

echo ""
echo "================================================"
echo "Cloudinary Gateway Tests Complete"
echo "================================================"