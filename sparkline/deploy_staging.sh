#!/bin/bash

set -e

echo "========================================="
echo "SPARKLINE STAGING DEPLOYMENT"
echo "========================================="
echo "Target: sparkline-staging (Fly.io)"
echo "Domain: api.viral.expert"
echo "Environment: STAGING_ENV=true"
echo "Database: sparkline-staging-db"
echo "========================================="

# Check git status
echo -e "\n📋 Git Status:"
git log --oneline -1

# Pre-deployment health check
echo -e "\n🔍 Pre-deployment Health Check:"
fly status -a sparkline-staging | head -10

# Deploy to staging
echo -e "\n🚀 Deploying to Staging..."
fly deploy --config fly.staging.toml --app sparkline-staging --strategy rolling

# Wait for deployment
echo -e "\n⏳ Waiting for deployment to stabilize..."
sleep 30

# Post-deployment health check
echo -e "\n✅ Post-deployment Health Check:"
fly status -a sparkline-staging

# Check logs for errors
echo -e "\n📊 Checking recent logs for errors..."
fly logs -a sparkline-staging --instance-id latest | tail -20

echo -e "\n========================================="
echo "✅ DEPLOYMENT COMPLETED"
echo "========================================="