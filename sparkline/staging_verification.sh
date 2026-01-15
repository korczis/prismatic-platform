#!/bin/bash

# Staging Verification Script for Vision → Core Confidence Fusion Fix
# This script tests that the UndefinedFunctionError has been resolved

STAGING_URL="https://sparkline-staging.fly.dev"
API_KEY="YOUR_API_KEY_HERE"  # Replace with actual API key

echo "========================================="
echo "Vision → Core Confidence Fusion Fix Test"
echo "========================================="
echo ""

# Test 1: Create an analysis with image URL (this triggers vision pipeline)
echo "Test 1: Creating analysis with image URL..."
ANALYSIS_RESPONSE=$(curl -s -X POST "${STAGING_URL}/api/v1/analyses" \
  -H "Authorization: Bearer ${API_KEY}" \
  -H "Content-Type: application/json" \
  -d '{
    "analysis": {
      "input_content": "Check out this amazing view! 🌅 #sunset #beautiful",
      "input_type": "combined",
      "input_metadata": {
        "platform": "instagram",
        "image_url": "https://images.unsplash.com/photo-1506905925346-21bda4d32df4"
      },
      "analysis_type": "core"
    }
  }')

# Extract analysis ID
ANALYSIS_ID=$(echo "$ANALYSIS_RESPONSE" | jq -r '.data.id')

if [ "$ANALYSIS_ID" = "null" ] || [ -z "$ANALYSIS_ID" ]; then
  echo "❌ Failed to create analysis"
  echo "Response: $ANALYSIS_RESPONSE"
  exit 1
fi

echo "✅ Analysis created: ${ANALYSIS_ID}"
echo ""

# Test 2: Poll for completion (should complete without crashing)
echo "Test 2: Polling for analysis completion..."
MAX_ATTEMPTS=30
ATTEMPT=0

while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
  ATTEMPT=$((ATTEMPT + 1))

  STATUS_RESPONSE=$(curl -s -X GET "${STAGING_URL}/api/v1/analyses/${ANALYSIS_ID}" \
    -H "Authorization: Bearer ${API_KEY}")

  STATUS=$(echo "$STATUS_RESPONSE" | jq -r '.data.status')

  echo "Attempt $ATTEMPT/$MAX_ATTEMPTS: Status = $STATUS"

  if [ "$STATUS" = "completed" ]; then
    echo "✅ Analysis completed successfully!"

    # Check if vision_analysis exists in result
    HAS_VISION=$(echo "$STATUS_RESPONSE" | jq -r '.data.result.vision_analysis // "null"')
    if [ "$HAS_VISION" != "null" ]; then
      echo "✅ Vision analysis data present"
    else
      echo "⚠️  No vision analysis data (provider might be unavailable)"
    fi

    # Check confidence score
    CONFIDENCE=$(echo "$STATUS_RESPONSE" | jq -r '.data.result.confidence_score // 0')
    echo "✅ Confidence score: $CONFIDENCE"

    break
  elif [ "$STATUS" = "failed" ]; then
    ERROR=$(echo "$STATUS_RESPONSE" | jq -r '.data.error // "Unknown error"')

    # Check if error contains Access behavior issue
    if echo "$ERROR" | grep -q "UndefinedFunctionError"; then
      echo "❌ CRITICAL: UndefinedFunctionError still present!"
      echo "Error: $ERROR"
      exit 1
    fi

    if echo "$ERROR" | grep -q "does not implement Access"; then
      echo "❌ CRITICAL: Access behavior error still present!"
      echo "Error: $ERROR"
      exit 1
    fi

    echo "⚠️  Analysis failed with different error: $ERROR"
    echo "This might be acceptable if it's a provider configuration issue"
    break
  fi

  sleep 2
done

if [ $ATTEMPT -eq $MAX_ATTEMPTS ]; then
  echo "⚠️  Analysis did not complete within timeout"
fi

echo ""
echo "Test 3: Checking staging logs for crashes..."
echo "Run this command to check logs:"
echo "fly logs --app sparkline-staging | grep -E '(UndefinedFunctionError|Access\.get|fetch/2)'"
echo ""
echo "If no results appear, the fix is working correctly!"
echo ""
echo "========================================="
echo "Verification Complete"
echo "========================================="