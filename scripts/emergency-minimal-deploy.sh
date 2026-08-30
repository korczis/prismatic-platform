#!/bin/bash
# Emergency minimal deployment - just push the config fix
set -euo pipefail

# Originally written for a specific ai_drift_db_config incident; ai_drift is
# retired and that config var no longer exists. The deploy command below is a
# generic no-cache/immediate-strategy emergency redeploy, so the text was fixed
# rather than deleting the script.
echo "🚨 EMERGENCY DEPLOYMENT: forcing an immediate no-cache redeploy"

# Use minimal build args to speed up deployment
fly deploy \
  --app prismatic-prod \
  --config fly.prod.toml \
  --strategy immediate \
  --no-cache \
  --verbose \
  --yes

echo "✅ Emergency deployment complete"