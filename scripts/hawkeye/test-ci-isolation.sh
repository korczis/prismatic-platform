#!/bin/bash
set -euo pipefail

# HAWKEYE CI Isolation Test Script
# This script simulates the CI job locally for testing purposes

set -Eeuo pipefail

echo "=========================================="
echo "HAWKEYE CI ISOLATION VERIFICATION (LOCAL)"
echo "=========================================="
echo ""
echo "This script simulates the GitLab CI job: hawkeye:isolation"
echo "CI job runs on changes to Hawkeye-related files"
echo ""

# Check for changes in Hawkeye-related files
echo "📂 Checking for Hawkeye-related changes..."
CHANGED_FILES=$(git diff --name-only HEAD~1 HEAD 2>/dev/null || echo "")

HAWKEYE_FILES=$(echo "$CHANGED_FILES" | grep -E "(apps/prismatic_hawkeye|legacy_redirect_controller|scripts/hawkeye|config/)" || true)

if [ -z "$HAWKEYE_FILES" ]; then
    echo "ℹ️  No Hawkeye-related changes detected (CI would skip this job)"
else
    echo "✅ Hawkeye-related changes detected:"
    echo "$HAWKEYE_FILES" | sed 's/^/  - /'
fi

echo ""
echo "🎯 Running HAWKEYE Isolation Verification..."
echo "Verifying Visitor Intelligence isolation boundaries..."
echo ""

# Run the mix task
mix hawkeye.isolation.verify

EXIT_CODE=$?

echo ""
if [ $EXIT_CODE -eq 0 ]; then
    echo "✅ Isolation verification complete (would pass in CI)"
else
    echo "❌ Isolation verification failed (would fail in CI)"
fi

echo ""
echo "=========================================="
echo "CI JOB CONFIGURATION REFERENCE:"
echo "=========================================="
echo ""
echo "Location: .gitlab-ci/test.yml"
echo "Job Name: hawkeye:isolation"
echo "Stage: test"
echo "Triggers on changes to:"
echo "  - apps/prismatic_hawkeye*/**/*"
echo "  - apps/prismatic_web/lib/prismatic_web/controllers/legacy_redirect_controller.ex"
echo "  - apps/prismatic_web/lib/prismatic_web/router.ex"
echo "  - scripts/hawkeye/*"
echo "  - config/*"
echo ""

exit $EXIT_CODE