#!/bin/bash

# Deploy to Fly.io with build fingerprinting metadata
# Usage: ./scripts/deploy-with-fingerprint.sh [staging|production]

set -e

# Determine target environment
TARGET="${1:-staging}"

if [ "$TARGET" = "staging" ]; then
    APP_NAME="sparkline-staging"
elif [ "$TARGET" = "production" ]; then
    APP_NAME="sparkline"
else
    echo "Error: Unknown target '$TARGET'. Use 'staging' or 'production'"
    exit 1
fi

# Capture build metadata
BUILD_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
BUILD_TIME=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

echo "================================"
echo "DEPLOYMENT FINGERPRINTING"
echo "================================"
echo "Target: $TARGET ($APP_NAME)"
echo "Build SHA: $BUILD_SHA"
echo "Build Time: $BUILD_TIME"
echo "================================"
echo ""

# Deploy with build args
echo "Deploying to $APP_NAME..."
fly deploy \
    --app "$APP_NAME" \
    --build-arg BUILD_SHA="$BUILD_SHA" \
    --build-arg BUILD_TIME="$BUILD_TIME"

echo ""
echo "================================"
echo "DEPLOYMENT COMPLETE"
echo "================================"
echo "Fingerprint: $BUILD_SHA @ $BUILD_TIME"
echo "Verify at: https://api.viral.expert/api/v1/health (or any endpoint)"
echo "================================"