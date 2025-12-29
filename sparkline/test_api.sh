#!/bin/bash

# Test SPARKLINE API endpoints

BASE_URL="http://localhost:4000/api/v1"
API_KEY="sk_***REMOVED***45"  # Replace with actual API key

echo "Testing SPARKLINE API"
echo "====================="

# Test health endpoint (no auth required)
echo -e "\n1. Testing health endpoint..."
curl -s http://localhost:4000/health | jq .

# Test main analyze endpoint
echo -e "\n2. Testing analyze endpoint (lite mode)..."
curl -s -X POST $BASE_URL/analyze \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Just launched our AI-powered analytics platform! 🚀 Get 50% off for the first 100 users. Join the revolution! #AI #StartUp #Innovation",
    "platform": "x",
    "mode": "lite"
  }' | jq .

# Test with Instagram content
echo -e "\n3. Testing analyze endpoint (Instagram)..."
curl -s -X POST $BASE_URL/analyze \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "New product drop! 📸 Swipe up for exclusive access. Limited quantities available. Link in bio for more details. #newdrop #exclusive #limitededition #fashion #style",
    "platform": "instagram",
    "mode": "lite"
  }' | jq .

# Test list analyses
echo -e "\n4. Testing list analyses..."
curl -s -X GET "$BASE_URL/analyses?page=1&per_page=10" \
  -H "Authorization: Bearer $API_KEY" | jq .

# Test statistics
echo -e "\n5. Testing statistics endpoint..."
curl -s -X GET $BASE_URL/analyses/stats \
  -H "Authorization: Bearer $API_KEY" | jq .

echo -e "\nAPI test complete!"