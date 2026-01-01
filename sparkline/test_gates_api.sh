#!/bin/bash

# Test script for Platform Decision Gates API

echo "Testing Platform Decision Gates API..."

curl -s -X POST http://localhost:4000/api/v1/analyze \
  -H "Content-Type: application/json" \
  -d @- <<EOF | jq '.platform_intelligence'
{
  "content": "Just shipped our new AI feature that reduces deployment time by 80%. Took months of hard work but seeing teams save hours daily makes it worth it.",
  "platform": "linkedin"
}
EOF