#!/bin/bash
# TLS Certificate Fix Verification Script
# Tests dual endpoint with Cloudinary image URL

echo "🔍 TLS Certificate Fix Verification"
echo "=================================="
echo "Testing staging API with Cloudinary image URL..."
echo ""

# Test payload with your exact Cloudinary URL
PAYLOAD='{
  "platform": "linkedin",
  "post_a": {
    "caption": "AI platform product launch",
    "content": "🚀 Excited to announce our revolutionary AI platform that transforms social media engagement!",
    "image_url": "https://res.cloudinary.com/dmvyewcrq/image/upload/v1767549606/syuitdaj127fksy219hr.jpg",
    "metadata": {"campaign_id":"launch-2025-a","variant":"excitement"}
  },
  "post_b": {
    "content": "💡 Introducing our game-changing AI solution that delivers measurable results for brands worldwide.",
    "metadata": {"campaign_id":"launch-2025-b","variant":"direct"}
  }
}'

echo "🚀 Making API call to staging..."
echo "URL: https://sparkline-staging.fly.dev/api/v1/analyze_jwt_dual"
echo ""

# Make the call and extract key vision information
RESPONSE=$(curl -s -X POST 'https://sparkline-staging.fly.dev/api/v1/analyze_jwt_dual?wait=true&timeout=60' \
  -H 'accept: application/json' \
  -H 'Authorization: Bearer ***REMOVED***' \
  -H 'Content-Type: application/json' \
  -d "$PAYLOAD")

echo "📊 API Response Status:"
if echo "$RESPONSE" | jq -e '.error' > /dev/null 2>&1; then
  echo "❌ API ERROR:"
  echo "$RESPONSE" | jq '.error'
  exit 1
else
  echo "✅ API call successful"
fi

echo ""
echo "🔍 Vision Analysis Results:"
echo "=========================="

# Extract vision status for post_a
INPUT_TYPE=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.input_type // "null"')
VISION_STATUS=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.vision.status // "null"')
REJECTION_REASON=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.vision.rejection_reason // "null"')
IMAGE_URL=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.vision.image_url // "null"')

echo "📝 Input Type: $INPUT_TYPE"
echo "👁️  Vision Status: $VISION_STATUS"
echo "🚫 Rejection Reason: $REJECTION_REASON"
echo "🖼️  Image URL: $IMAGE_URL"

echo ""
echo "🎯 TLS Fix Verification:"
echo "======================="

# Check for success indicators
if [[ "$INPUT_TYPE" == "combined" ]] || [[ "$INPUT_TYPE" == "image" ]]; then
  echo "✅ Input type correctly identifies image content"
else
  echo "❌ Input type: $INPUT_TYPE (expected 'combined' or 'image')"
fi

if [[ "$VISION_STATUS" != "error" ]]; then
  echo "✅ Vision processing attempted (not blocked by TLS errors)"
else
  echo "❌ Vision status is 'error' - checking reason..."
fi

if [[ "$REJECTION_REASON" != "vision_pipeline_error" ]]; then
  echo "✅ No vision pipeline errors"
else
  echo "❌ Vision pipeline error detected - TLS fix may not be working"
fi

if [[ "$IMAGE_URL" == "https://res.cloudinary.com"* ]]; then
  echo "✅ Cloudinary image URL properly processed"
else
  echo "⚠️  Image URL: $IMAGE_URL"
fi

echo ""
echo "🏆 Overall Assessment:"
echo "===================="

if [[ "$VISION_STATUS" == "success" ]]; then
  echo "🎉 PERFECT! TLS certificate fix is working - vision analysis succeeded"
  exit 0
elif [[ "$VISION_STATUS" == "failed" ]] && [[ "$REJECTION_REASON" != "vision_pipeline_error" ]]; then
  echo "✅ TLS fix working - vision attempted but failed for non-TLS reasons (URL fetch/validation)"
  exit 0
elif [[ "$REJECTION_REASON" == "vision_pipeline_error" ]]; then
  echo "❌ TLS certificate issue still present - vision pipeline error detected"
  exit 1
else
  echo "⚠️  Inconclusive - vision status: $VISION_STATUS, reason: $REJECTION_REASON"
  exit 1
fi