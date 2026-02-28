#!/bin/bash
# Emergency minimal deployment - just push the config fix
set -euo pipefail

echo "🚨 EMERGENCY DEPLOYMENT: Database config fix"
echo "Deploying minimal fix for ai_drift_db_config variable"

# Use minimal build args to speed up deployment
fly deploy \
  --app prismatic-prod \
  --config fly.prod.toml \
  --strategy immediate \
  --no-cache \
  --verbose \
  --yes

echo "✅ Emergency deployment complete"