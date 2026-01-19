#!/bin/bash

# Capture baseline staging responses
echo "Capturing baseline staging state..."

# Test 1: Text-only viral content
curl -s -X POST "https://prismatic-staging.fly.dev/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{
    "text": "Just discovered this amazing new product that everyone needs to try! It literally changed my life overnight. Click the link in my bio to get 50% off TODAY ONLY!!! #amazing #musthave #sale",
    "context": {
      "platform": "instagram",
      "user_metrics": {"followers": 50000, "engagement_rate": 0.08}
    }
  }' | jq '.' > /tmp/audit/baseline_text_viral.json

# Test 2: Combined input
curl -s -X POST "https://prismatic-staging.fly.dev/api/v1/jwt/analyze" \
  -H "Content-Type: application/json" \
  -d '{
    "text": "Check out this amazing product!",
    "image_url": "https://example.com/product.jpg",
    "context": {
      "platform": "twitter",
      "user_metrics": {"followers": 1000}
    }
  }' | jq '.' > /tmp/audit/baseline_combined.json

echo "Baseline captured to /tmp/audit/"
ls -la /tmp/audit/baseline_*.json